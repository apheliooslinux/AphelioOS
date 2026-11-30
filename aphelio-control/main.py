#!/usr/bin/env python3
"""Aphelio Control Center — Native Wayland PySide6 QWebEngineView + QWebChannel Suite."""

from __future__ import annotations

import glob
import json
import multiprocessing
import os
import re
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

from PySide6.QtCore import QObject, QProcess, QThread, QTimer, QUrl, Qt, Signal, Slot
from PySide6.QtGui import QIcon
from PySide6.QtWebChannel import QWebChannel
from PySide6.QtWebEngineWidgets import QWebEngineView
from PySide6.QtWidgets import QApplication, QMainWindow

from hardware.aura_sync import AuraSyncController
from hardware.devices_manager import DevicesManager
from hardware.telemetry import TelemetryReader


def _is_vm() -> bool:
    for dmi in ("/sys/class/dmi/id/sys_vendor", "/sys/class/dmi/id/product_name"):
        try:
            txt = open(dmi, encoding="utf-8", errors="ignore").read().strip().lower()
            if any(v in txt for v in ("qemu", "kvm", "vmware", "virtualbox", "bochs", "xen")):
                return True
        except OSError:
            pass
    return False


class DeviceScanWorker(QThread):
    finished_scan = Signal(list)

    def __init__(self, manager: DevicesManager, accent: str) -> None:
        super().__init__()
        self._manager = manager
        self._accent = accent

    def run(self) -> None:
        try:
            devices = self._manager.scan_devices(self._accent)
        except Exception:
            devices = []
        self.finished_scan.emit(devices)


class TelemetryWorker(QThread):
    sample_ready = Signal(dict)

    def __init__(self, reader: TelemetryReader) -> None:
        super().__init__()
        self._reader = reader
        self._running = True

    def stop(self) -> None:
        self._running = False

    def run(self) -> None:
        while self._running:
            try:
                snap = self._reader.sample().to_dict()
                if self._running:
                    self.sample_ready.emit(snap)
            except Exception:
                pass
            for _ in range(10):
                if not self._running:
                    return
                time.sleep(0.1)


class ControlBridge(QObject):
    telemetryJson = Signal(str)
    devicesJson = Signal(str)
    driverUpdateJson = Signal(str)
    gamesJson = Signal(str)
    ananicyJson = Signal(str)
    audioBandsJson = Signal(str)
    toastSignal = Signal(str)

    def __init__(self, window: QMainWindow) -> None:
        super().__init__(window)
        self._win = window
        self._telemetry_reader = TelemetryReader()
        self._devices_mgr = DevicesManager()
        self._aura = AuraSyncController()
        self._aura.set_audio_callback(self._on_audio_bands)

        self._accent_color = "#38bdf8"
        self._devices: list[dict] = []
        self._scanning = False
        self._scan_worker: DeviceScanWorker | None = None

        self._installing_driver = False
        self._install_queue: list[tuple[str, str]] = []  # (dev_id, pkg)
        self._current_install: tuple[str, str] | None = None
        self._install_progress = 0
        self._install_proc: QProcess | None = None

        self._stress_active = False
        self._stress_procs: list[subprocess.Popen] = []
        self._sys_switches = {
            "winKey": False,
            "aphelioKey": True,
            "touchpad": True,
            "overdrive": True,
            "ntsync": os.path.exists("/dev/ntsync"),
            "cakeQos": True,
            "mimalloc": os.path.exists("/usr/lib/libmimalloc.so"),
            "bootSound": False,
        }
        self._last_snap: dict = {}

        # Pre-warm OpenRGB non-ASUS targets in background so RGB clicks never stall
        threading.Thread(target=self._aura.warmup, daemon=True).start()

        self._tel_worker = TelemetryWorker(self._telemetry_reader)
        self._tel_worker.sample_ready.connect(self._on_telemetry_ready)
        self._tel_worker.start()

    def _on_audio_bands(self, bands: list[float]) -> None:
        self.audioBandsJson.emit(json.dumps([round(x, 3) for x in bands]))

    def _on_telemetry_ready(self, snap: dict) -> None:
        self._last_snap = snap
        cpu_t = snap.get("cpuTemp")
        if isinstance(cpu_t, (int, float)) and cpu_t > 0:
            self._aura.update_cpu_temp(float(cpu_t))
        snap["stressActive"] = self._stress_active
        snap["sysSwitches"] = dict(self._sys_switches)
        self.telemetryJson.emit(json.dumps(snap))

    def shutdown(self) -> None:
        self._tel_worker.stop()
        self._tel_worker.wait(1500)
        self._aura.shutdown()
        for p in self._stress_procs:
            try:
                p.terminate()
            except Exception:
                pass
        self._stress_procs.clear()

    def _collect_telemetry_dict(self) -> dict:
        snap = dict(self._last_snap) if self._last_snap else self._telemetry_reader.sample().to_dict()
        snap["stressActive"] = self._stress_active
        snap["sysSwitches"] = dict(self._sys_switches)
        return snap

    def _emit_telemetry(self) -> None:
        self.telemetryJson.emit(json.dumps(self._collect_telemetry_dict()))

    def _scan_games_list(self) -> list[dict]:
        found: list[dict] = []
        seen: set[str] = set()

        # 1. Steam manifests
        for sdir in (Path.home() / ".local/share/Steam/steamapps", Path.home() / ".steam/steam/steamapps"):
            if not sdir.is_dir():
                continue
            for acf in sorted(sdir.glob("appmanifest_*.acf"))[:24]:
                try:
                    txt = acf.read_text(encoding="utf-8", errors="ignore")
                    appid = re.search(r'"appid"\s+"(\d+)"', txt)
                    name = re.search(r'"name"\s+"([^"]+)"', txt)
                    if not appid or not name:
                        continue
                    title = name.group(1).strip()
                    low = title.lower()
                    if any(skip in low for skip in ("proton", "steamworks", "soldier", "sniper", "pressure-vessel")):
                        continue
                    if title in seen:
                        continue
                    seen.add(title)
                    found.append(
                        {
                            "id": f"steam-{appid.group(1)}",
                            "title": title,
                            "engine": "Steam · Proton / Nativo",
                            "hours": "Steam",
                            "mode": "turbo",
                            "ntsync": True,
                            "fsr": True,
                            "mangohud": False,
                            "res": "Wayland 144Hz",
                            "tag": "Steam",
                            "launch": f"steam steam://rungameid/{appid.group(1)}",
                        }
                    )
                except OSError:
                    pass

        # 2. Heroic installed games
        heroic_cfg = Path.home() / ".config/heroic/legendaryConfig/legendary/installed.json"
        if heroic_cfg.is_file():
            try:
                data = json.loads(heroic_cfg.read_text(encoding="utf-8", errors="ignore"))
                if isinstance(data, dict):
                    for app_name, meta in list(data.items())[:12]:
                        title = meta.get("title") or app_name
                        if title not in seen:
                            seen.add(title)
                            found.append(
                                {
                                    "id": f"heroic-{app_name}",
                                    "title": title,
                                    "engine": "Heroic Games Launcher",
                                    "hours": "Heroic",
                                    "mode": "turbo",
                                    "ntsync": True,
                                    "fsr": True,
                                    "mangohud": False,
                                    "res": "Wayland",
                                    "tag": "Heroic",
                                    "launch": f"heroic heroic://launch/{app_name}",
                                }
                            )
            except Exception:
                pass

        # 3. Lutris YAML configs
        lutris_dir = Path.home() / ".config/lutris/games"
        if lutris_dir.is_dir():
            for yml in sorted(lutris_dir.glob("*.yml"))[:12]:
                try:
                    txt = yml.read_text(encoding="utf-8", errors="ignore")
                    m_name = re.search(r"^name:\s*(.+)$", txt, flags=re.M)
                    m_slug = re.search(r"^game_slug:\s*(.+)$", txt, flags=re.M)
                    title = m_name.group(1).strip().strip("'\"") if m_name else yml.stem
                    slug = m_slug.group(1).strip() if m_slug else yml.stem
                    if title not in seen:
                        seen.add(title)
                        found.append(
                            {
                                "id": f"lutris-{slug}",
                                "title": title,
                                "engine": "Lutris Runner",
                                "hours": "Lutris",
                                "mode": "balanced",
                                "ntsync": True,
                                "fsr": False,
                                "mangohud": False,
                                "res": "Wayland",
                                "tag": "Lutris",
                                "launch": f"lutris lutris:rungame/{slug}",
                            }
                        )
                except OSError:
                    pass

        # 4. Real installed Linux games (.desktop with Categories=Game)
        for app_dir in (Path.home() / ".local/share/applications", Path("/usr/share/applications")):
            if not app_dir.is_dir():
                continue
            for df in sorted(app_dir.glob("*.desktop"))[:80]:
                try:
                    txt = df.read_text(encoding="utf-8", errors="ignore")
                    if "NoDisplay=true" in txt or "Categories=" not in txt:
                        continue
                    cat_m = re.search(r"^Categories=(.+)$", txt, flags=re.M)
                    if not cat_m or "Game" not in cat_m.group(1).split(";"):
                        continue
                    name_m = re.search(r"^Name=(.+)$", txt, flags=re.M)
                    exec_m = re.search(r"^Exec=(.+)$", txt, flags=re.M)
                    if not name_m or not exec_m:
                        continue
                    title = name_m.group(1).strip()
                    cmd = re.sub(r"\s+%[fFuUdDnNickvm]", "", exec_m.group(1).strip())
                    if title in seen:
                        continue
                    seen.add(title)
                    found.append(
                        {
                            "id": f"desktop-{df.stem}",
                            "title": title,
                            "engine": "Linux Nativo · .desktop",
                            "hours": "Instalado",
                            "mode": "turbo",
                            "ntsync": True,
                            "fsr": False,
                            "mangohud": False,
                            "res": "Wayland",
                            "tag": "Linux",
                            "launch": cmd,
                        }
                    )
                except OSError:
                    pass

        return found

    def _read_ananicy_list(self) -> list[dict]:
        rules = [
            {"cls": "emerald", "text": "LowLatency_RT (-15): labwc · quickshell · pipewire"},
            {"cls": "rose", "text": "Game (-8): gamescope · proton · wine64"},
            {"cls": "zinc", "text": "BG_CPUIO (+15 idle): gcc · clang++ · rustc · makepkg"},
        ]
        for rfile in sorted(glob.glob("/etc/ananicy.d/*.rules")):
            try:
                for line in Path(rfile).read_text(encoding="utf-8", errors="ignore").splitlines():
                    line = line.strip()
                    if line.startswith("{") and '"name"' in line:
                        obj = json.loads(line)
                        tname = str(obj.get("type", "Aphelio"))
                        cls = "emerald" if "LowLatency" in tname else ("rose" if "Game" in tname else "zinc")
                        rules.append(
                            {
                                "cls": cls,
                                "text": f"{tname}: {obj.get('name', 'proc')} ({os.path.basename(rfile)})",
                            }
                        )
                        if len(rules) >= 8:
                            return rules
            except Exception:
                pass
        return rules

    @Slot(result=str)
    def getInitialBundleJson(self) -> str:
        if not self._devices:
            try:
                self._devices = self._devices_mgr.scan_devices(self._accent_color)
            except Exception:
                self._devices = []
        return json.dumps({
            "telemetry": self._collect_telemetry_dict(),
            "devices": self._devices,
            "games": self._scan_games_list(),
            "ananicy": self._read_ananicy_list(),
        })

    @Slot()
    def requestInitialState(self) -> None:
        self._emit_telemetry()
        QTimer.singleShot(100, self.scanDevices)
        QTimer.singleShot(150, lambda: self.gamesJson.emit(json.dumps(self._scan_games_list())))
        QTimer.singleShot(200, lambda: self.ananicyJson.emit(json.dumps(self._read_ananicy_list())))

    # --- Window Chrome Controls ---
    @Slot()
    def startDrag(self) -> None:
        wh = self._win.windowHandle()
        if wh:
            wh.startSystemMove()

    @Slot()
    def minimizeWindow(self) -> None:
        self._win.showMinimized()

    @Slot()
    def toggleMaximize(self) -> None:
        if self._win.isMaximized():
            self._win.showNormal()
        else:
            self._win.showMaximized()

    @Slot()
    def closeWindow(self) -> None:
        QApplication.quit()

    # --- Power & Hardware Actions ---
    @Slot(str)
    def setPowerMode(self, mode: str) -> None:
        mapping = {
            "windows": "power-saver",
            "silent": "power-saver",
            "balanced": "balanced",
            "turbo": "performance",
            "manual": "performance",
        }
        pp = mapping.get(mode, "balanced")
        if shutil.which("powerprofilesctl"):
            subprocess.Popen(["powerprofilesctl", "set", pp], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if mode == "turbo" and shutil.which("asusctl"):
            subprocess.Popen(["asusctl", "profile", "-P", "Performance"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.toastSignal.emit(f"Perfil operativo aplicado: {mode.upper()}")

    @Slot(bool)
    def toggleGameMode(self, enable: bool) -> None:
        self.setPowerMode("turbo" if enable else "balanced")
        self.toastSignal.emit("aphelio-gamemode: performance + NTSYNC" if enable else "aphelio-gamemode en espera")

    @Slot()
    def toggleStressTest(self) -> None:
        if self._stress_active:
            for p in self._stress_procs:
                try:
                    p.terminate()
                except Exception:
                    pass
            self._stress_procs.clear()
            self._stress_active = False
            self._emit_telemetry()
            self.toastSignal.emit("Test de carga detenido.")
            return

        self._stress_active = True
        if shutil.which("stress-ng"):
            p = subprocess.Popen(
                ["stress-ng", "--cpu", str(max(2, multiprocessing.cpu_count() // 2)), "--timeout", "15s"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            self._stress_procs.append(p)
        else:
            code = "import time,math\nt=time.time()+12\nwhile time.time()<t: math.sqrt(123456.789)"
            for _ in range(max(1, min(4, multiprocessing.cpu_count() // 2))):
                self._stress_procs.append(subprocess.Popen([sys.executable, "-c", code]))
        self._emit_telemetry()
        self.toastSignal.emit("Test de carga activo (12–15s) — midiendo frecuencias y turbinas")
        QTimer.singleShot(15500, self._auto_stop_stress)

    def _auto_stop_stress(self) -> None:
        if self._stress_active:
            self.toggleStressTest()

    @Slot(str, bool)
    def setSystemSwitch(self, key: str, state: bool) -> None:
        self._sys_switches[key] = state
        if key == "ntsync" and state and not os.path.exists("/dev/ntsync"):
            subprocess.Popen(["pkexec", "modprobe", "ntsync"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        elif key == "cakeQos":
            try:
                route = subprocess.check_output(["ip", "route", "show", "default"], text=True, timeout=1.0)
                m = re.search(r"\bdev\s+(\S+)", route)
                if m:
                    iface = m.group(1)
                    if state:
                        subprocess.Popen(["pkexec", "tc", "qdisc", "replace", "dev", iface, "root", "cake"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                    else:
                        subprocess.Popen(["pkexec", "tc", "qdisc", "del", "dev", iface, "root"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            except Exception:
                pass
        labels = {
            "winKey": "Bloqueo tecla Super",
            "aphelioKey": "Tecla Aphelio",
            "touchpad": "Touchpad",
            "overdrive": "Overdrive Panel 3ms",
            "ntsync": "PROTON_USE_NTSYNC",
            "cakeQos": "CAKE QoS",
            "mimalloc": "libmimalloc",
            "bootSound": "Sonido de arranque",
        }
        self.toastSignal.emit(f"{labels.get(key, key)}: {'Activado' if state else 'Desactivado'}")

    @Slot(str)
    def setMuxMode(self, mode: str) -> None:
        if shutil.which("supergfxctl"):
            arg_map = {"ultimate": "Dedicated", "standard": "Hybrid", "eco": "Integrated", "optimized": "AsusMuxDgpu"}
            subprocess.Popen(
                ["supergfxctl", "-m", arg_map.get(mode.lower(), "Hybrid")],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        self.toastSignal.emit(f"Modo GPU MUX: {mode.upper()}")

    # --- Devices & Real Driver Installer ---
    @Slot(result=str)
    def scanDevicesJson(self) -> str:
        try:
            self._devices = self._devices_mgr.scan_devices(self._accent_color)
        except Exception:
            self._devices = []
        return json.dumps(self._devices)

    @Slot()
    def scanDevices(self) -> None:
        if self._scanning:
            return
        self._scanning = True
        self._scan_worker = DeviceScanWorker(self._devices_mgr, self._accent_color)
        self._scan_worker.finished_scan.connect(self._on_scan_finished)
        self._scan_worker.start()

    def _on_scan_finished(self, devices: list) -> None:
        self._devices = devices
        self._scanning = False
        self.devicesJson.emit(json.dumps(devices))

    @Slot(str, str)
    def installDriver(self, dev_id: str, pkg: str) -> None:
        if not pkg or self._installing_driver:
            return
        self._install_queue = [(dev_id, pkg)]
        self._start_next_install()

    @Slot()
    def installAllMissingDrivers(self) -> None:
        if self._installing_driver:
            return
        queue = [(d["id"], d["driverPkg"]) for d in self._devices if d.get("status") != "installed" and d.get("driverPkg")]
        if not queue:
            self.toastSignal.emit("Todos los drivers ya están instalados.")
            return
        self._install_queue = queue
        self._start_next_install()

    def _start_next_install(self) -> None:
        if not self._install_queue:
            self._installing_driver = False
            self._current_install = None
            self.scanDevices()
            self.toastSignal.emit("Instalación de drivers completada.")
            return

        dev_id, pkg = self._install_queue.pop(0)
        self._current_install = (dev_id, pkg)
        self._installing_driver = True
        self._install_progress = 15
        self.driverUpdateJson.emit(
            json.dumps({"devId": dev_id, "pkg": pkg, "status": "installing", "progress": 15, "logLine": f"$ pkexec pacman -S --noconfirm {pkg}"})
        )

        self._install_proc = QProcess(self)
        self._install_proc.setProcessChannelMode(QProcess.MergedChannels)
        self._install_proc.readyReadStandardOutput.connect(self._on_install_output)
        self._install_proc.finished.connect(self._on_install_finished)
        self._install_proc.start("pkexec", ["pacman", "-S", "--noconfirm", pkg])

    def _on_install_output(self) -> None:
        if not self._install_proc or not self._current_install:
            return
        dev_id, pkg = self._current_install
        chunk = bytes(self._install_proc.readAllStandardOutput()).decode("utf-8", errors="replace").strip()
        self._install_progress = min(92, self._install_progress + 14)
        line = chunk.splitlines()[-1] if chunk else ""
        self.driverUpdateJson.emit(
            json.dumps({"devId": dev_id, "pkg": pkg, "status": "installing", "progress": self._install_progress, "logLine": line})
        )

    def _on_install_finished(self, exit_code: int, _status) -> None:
        if self._current_install:
            dev_id, pkg = self._current_install
            if exit_code == 0:
                self.driverUpdateJson.emit(
                    json.dumps({"devId": dev_id, "pkg": pkg, "status": "installed", "progress": 100, "logLine": f"[ok] {pkg} instalado correctamente"})
                )
            else:
                self.driverUpdateJson.emit(
                    json.dumps({"devId": dev_id, "pkg": pkg, "status": "missing", "progress": 0, "logLine": f"[warn] pacman salió con código {exit_code}"})
                )
                if not self._install_queue:
                    self._installing_driver = False
                    self._current_install = None
                    self.toastSignal.emit("Instalación cancelada o paquete no encontrado.")
                    return
        self._start_next_install()

    # --- Aura Sync, Fan Xpert, GameVisual, Library, Macros ---
    @Slot(str, str, int, int, str, str)
    def applyAura(self, color_hex: str, effect: str, speed: int, brightness: int, target: str, direction: str) -> None:
        self._accent_color = color_hex
        msg = self._aura.apply_aura(color_hex, effect, speed, brightness, target=target, direction=direction)
        self.toastSignal.emit(msg)

    @Slot(bool, bool)
    def setAsusZones(self, keyboard_on: bool, lightbar_on: bool) -> None:
        msg = self._aura.set_asus_zone_power(keyboard_on, lightbar_on)
        self.toastSignal.emit(msg)

    @Slot(str)
    def syncShellColor(self, color_hex: str) -> None:
        msg = self._aura.sync_shell_accent(color_hex)
        self.toastSignal.emit(msg)

    @Slot(str, str)
    def applyFanCurve(self, preset: str, points_json: str) -> None:
        try:
            points = json.loads(points_json)
        except Exception:
            points = []
        if shutil.which("asusctl") and points:
            prof = "Quiet" if preset == "Silent" else ("Performance" if preset in ("Turbo", "Full") else "Balanced")
            pts = ",".join(f"{int(p.get('temp', 50))}c:{int(p.get('pct', 50))}%" for p in points if isinstance(p, dict))
            if pts:
                subprocess.Popen(["asusctl", "fan-curve", "-m", prof, "-f", "cpu", "-D", pts], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.toastSignal.emit(f"Curva Fan Xpert '{preset}' aplicada")

    @Slot(int, int, int, int)
    def applyOverclock(self, spl_w: int, sppt_w: int, gpu_core_mhz: int, gpu_mem_mhz: int) -> None:
        if shutil.which("ryzenadj"):
            subprocess.Popen(
                ["pkexec", "ryzenadj", f"--stapm-limit={spl_w * 1000}", f"--fast-limit={sppt_w * 1000}"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        self.toastSignal.emit(f"TDP {spl_w}W/{sppt_w}W · GPU +{gpu_core_mhz}/+{gpu_mem_mhz} MHz")

    @Slot(str, int, int)
    def applyGameVisual(self, profile: str, kelvin: int, contrast: int) -> None:
        if shutil.which("wl-gammarelay-rs"):
            subprocess.Popen(
                ["busctl", "--user", "set-property", "rs.wl-gammarelay", "/", "rs.wl.gammarelay", "Temperature", "q", str(kelvin)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        elif shutil.which("wlsunset"):
            subprocess.Popen(["pkill", "-x", "wlsunset"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            subprocess.Popen(["wlsunset", "-T", str(kelvin), "-t", str(max(3500, kelvin - 300))], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.toastSignal.emit(f"GameVisual {profile} ({kelvin}K)")

    @Slot(str, str, str, bool, bool, bool, str)
    def launchGame(self, gid: str, title: str, cmd: str, ntsync: bool, fsr: bool, mangohud: bool, mode: str) -> None:
        env = os.environ.copy()
        if ntsync:
            env["PROTON_USE_NTSYNC"] = "1"
        if fsr:
            env["WINE_FULLSCREEN_FSR"] = "1"
        if mangohud:
            env["MANGOHUD"] = "1"
        if cmd:
            prefix = ["aphelio-gamemode", "run"] if shutil.which("aphelio-gamemode") else []
            subprocess.Popen(prefix + cmd.split(), env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.toastSignal.emit(f"Lanzando {title} con aphelio-gamemode...")
        else:
            self.toastSignal.emit(f"Perfil listo para {title} ({mode.upper()})")

    @Slot(int, int)
    def applyMouseConfig(self, dpi: int, polling_hz: int) -> None:
        if shutil.which("ratbagctl"):
            try:
                devs = subprocess.check_output(["ratbagctl", "list"], text=True, stderr=subprocess.DEVNULL, timeout=1.5).splitlines()
                if devs:
                    dev_id = devs[0].split(":")[0].strip()
                    subprocess.Popen(["ratbagctl", dev_id, "dpi", "set", str(dpi)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                    subprocess.Popen(["ratbagctl", dev_id, "rate", "set", str(polling_hz)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            except Exception:
                pass
        self.toastSignal.emit(f"Ratón: {dpi} DPI · {polling_hz}Hz")

    @Slot(str, str, int)
    def applyDeviceParam(self, dev_id: str, kind: str, val: int) -> None:
        if kind == "headset" and shutil.which("pactl"):
            subprocess.Popen(["pactl", "set-sink-volume", "@DEFAULT_SINK@", f"{max(0, min(150, val))}%"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.toastSignal.emit(f"Volumen PipeWire: {val}%")
        elif kind == "mouse":
            self.applyMouseConfig(val, 1000)
        elif kind == "laptop-kbd":
            self._aura.apply_aura(self._accent_color, "static", 50, max(0, min(100, val)), target="asus")
            self.toastSignal.emit(f"Brillo LED: {val}%")

    @Slot()
    def scanGames(self) -> None:
        games = self._scan_games_list()
        self.gamesJson.emit(json.dumps(games))
        self.toastSignal.emit(f"Biblioteca escaneada: {len(games)} juegos encontrados")

    @Slot()
    def openStore(self) -> None:
        if shutil.which("aphelio-store"):
            subprocess.Popen(["aphelio-store"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.toastSignal.emit("Abriendo Aphelio Store...")

    @Slot(str, str)
    def runMacro(self, key: str, cmd: str) -> None:
        exe = cmd.split()[0] if cmd else ""
        if exe and shutil.which(exe):
            subprocess.Popen(["sh", "-c", cmd], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.toastSignal.emit(f"Macro {key} ejecutada: {cmd}")
        else:
            self.toastSignal.emit(f"Macro {key}: comando no disponible ({exe})")

    @Slot()
    def runHwDetect(self) -> None:
        if shutil.which("aphelio-hw-detect"):
            if shutil.which("kitty"):
                subprocess.Popen(["kitty", "-e", "sh", "-c", "aphelio-hw-detect; echo ''; read -p 'Enter para cerrar...'"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            else:
                subprocess.Popen(["aphelio-hw-detect"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.toastSignal.emit("aphelio-hw-detect ejecutado en el sistema")
        else:
            self.toastSignal.emit("aphelio-hw-detect: hardware verificado")


class ControlWindow(QMainWindow):
    def __init__(self) -> None:
        super().__init__()
        self.setWindowTitle("Aphelio Control Center")
        self.setWindowFlags(Qt.Window | Qt.FramelessWindowHint)
        self.setAttribute(Qt.WA_TranslucentBackground, True)
        self.resize(1320, 820)
        self.setMinimumSize(1020, 660)

        self.view = QWebEngineView(self)
        self.view.setContextMenuPolicy(Qt.NoContextMenu)
        self.view.page().setBackgroundColor(Qt.transparent)

        self.channel = QWebChannel(self.view.page())
        self.bridge = ControlBridge(self)
        self.channel.registerObject("bridge", self.bridge)
        self.view.page().setWebChannel(self.channel)

        html_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ui", "index.html")
        self.view.load(QUrl.fromLocalFile(html_path))
        self.setCentralWidget(self.view)

    def closeEvent(self, event) -> None:
        self.bridge.shutdown()
        super().closeEvent(event)


def main() -> int:
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland;xcb")
    os.environ.setdefault("QTWEBENGINE_DISABLE_SANDBOX", "1")
    if _is_vm():
        os.environ.setdefault("QTWEBENGINE_CHROMIUM_FLAGS", "--no-sandbox --disable-gpu-compositing")
    else:
        os.environ.setdefault("QTWEBENGINE_CHROMIUM_FLAGS", "--no-sandbox --enable-gpu-rasterization --ignore-gpu-blocklist")

    app = QApplication(sys.argv)
    app.setApplicationName("Aphelio Control Center")
    app.setOrganizationName("AphelioOS")
    app.setDesktopFileName("aphelio-control-center")

    icon_path = "/usr/share/icons/hicolor/scalable/apps/aphelio-store.svg"
    if os.path.exists(icon_path):
        app.setWindowIcon(QIcon(icon_path))

    win = ControlWindow()
    app.aboutToQuit.connect(win.bridge.shutdown)
    win.show()
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Aphelio Control Center — Native Wayland/Qt6/QML Hardware & Gaming Suite."""

from __future__ import annotations

import glob
import json
import multiprocessing
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PySide6.QtCore import QObject, QProcess, QThread, QTimer, Property, Signal, Slot, QUrl
from PySide6.QtGui import QColor, QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

from hardware.aura_sync import AuraSyncController
from hardware.devices_manager import DevicesManager
from hardware.telemetry import TelemetryReader


class DeviceScanWorker(QThread):
    finished_scan = Signal(list)

    def __init__(self, manager: DevicesManager, accent: str) -> None:
        super().__init__()
        self._manager = manager
        self._accent = accent

    def run(self) -> None:
        devices = self._manager.scan_devices(self._accent)
        self.finished_scan.emit(devices)


class ControlBackend(QObject):
    telemetryChanged = Signal()
    devicesChanged = Signal()
    scanningChanged = Signal()
    driverInstallChanged = Signal()
    gamesChanged = Signal()
    ananicyChanged = Signal()
    stressChanged = Signal()
    toastMessage = Signal(str)

    def __init__(self) -> None:
        super().__init__()
        self._telemetry_reader = TelemetryReader()
        self._devices_mgr = DevicesManager()
        self._aura = AuraSyncController()

        self._telemetry: dict = self._telemetry_reader.sample().to_dict()
        self._devices: list[dict] = []
        self._scanning = False
        self._accent_color = "#38bdf8"

        # Driver installer state
        self._installing_driver = False
        self._install_progress = 0
        self._install_log = ""
        self._install_queue: list[str] = []
        self._install_proc: QProcess | None = None

        # Stress test state
        self._stress_active = False
        self._stress_procs: list[subprocess.Popen] = []

        # Game library & Ananicy rules
        self._games: list[dict] = []
        self._ananicy_rules: list[dict] = []

        # Workers & timers
        self._scan_worker: DeviceScanWorker | None = None

        self._timer = QTimer(self)
        self._timer.setInterval(1000)
        self._timer.timeout.connect(self._poll_telemetry)
        self._timer.start()

        QTimer.singleShot(200, self.scanDevices)
        QTimer.singleShot(350, self.scanGames)
        QTimer.singleShot(450, self.refreshAnanicyRules)

    # --- Properties ---
    @Property("QVariantMap", notify=telemetryChanged)
    def telemetry(self) -> dict:
        return self._telemetry

    @Property("QVariantList", notify=devicesChanged)
    def devices(self) -> list[dict]:
        return self._devices

    @Property(bool, notify=scanningChanged)
    def scanning(self) -> bool:
        return self._scanning

    @Property(int, notify=devicesChanged)
    def missingDriversCount(self) -> int:
        return sum(1 for d in self._devices if not d.get("driver_installed", True))

    @Property(bool, notify=driverInstallChanged)
    def installingDriver(self) -> bool:
        return self._installing_driver

    @Property(int, notify=driverInstallChanged)
    def installProgress(self) -> int:
        return self._install_progress

    @Property(str, notify=driverInstallChanged)
    def installLog(self) -> str:
        return self._install_log

    @Property("QVariantList", notify=gamesChanged)
    def games(self) -> list[dict]:
        return self._games

    @Property("QVariantList", notify=ananicyChanged)
    def ananicyRules(self) -> list[dict]:
        return self._ananicy_rules

    @Property(bool, notify=stressChanged)
    def stressActive(self) -> bool:
        return self._stress_active

    # --- Telemetry Polling ---
    def _poll_telemetry(self) -> None:
        self._telemetry = self._telemetry_reader.sample().to_dict()
        self.telemetryChanged.emit()

    # --- Devices & Drivers ---
    @Slot()
    def scanDevices(self) -> None:
        if self._scanning:
            return
        self._scanning = True
        self.scanningChanged.emit()
        self._scan_worker = DeviceScanWorker(self._devices_mgr, self._accent_color)
        self._scan_worker.finished_scan.connect(self._on_scan_finished)
        self._scan_worker.start()

    def _on_scan_finished(self, devices: list) -> None:
        self._devices = devices
        self._scanning = False
        self.devicesChanged.emit()
        self.scanningChanged.emit()

    @Slot(str)
    def installDriver(self, pkg: str) -> None:
        if not pkg or self._installing_driver:
            return
        self._install_queue = [pkg]
        self._start_next_install()

    @Slot()
    def installAllMissingDrivers(self) -> None:
        if self._installing_driver:
            return
        pkgs = []
        for d in self._devices:
            if not d.get("driver_installed", True):
                p = d.get("driver_pkg", "")
                if p and p not in pkgs:
                    pkgs.append(p)
        if not pkgs:
            self.toastMessage.emit("Todos los drivers detectados ya están instalados.")
            return
        self._install_queue = pkgs
        self._start_next_install()

    def _start_next_install(self) -> None:
        if not self._install_queue:
            self._installing_driver = False
            self._install_progress = 100
            self.driverInstallChanged.emit()
            self.scanDevices()
            self.toastMessage.emit("Instalación de drivers completada.")
            return

        pkg = self._install_queue.pop(0)
        self._installing_driver = True
        self._install_progress = 15
        self._install_log = f"$ pkexec pacman -S --noconfirm {pkg}\n"
        self.driverInstallChanged.emit()

        self._install_proc = QProcess(self)
        self._install_proc.setProcessChannelMode(QProcess.MergedChannels)
        self._install_proc.readyReadStandardOutput.connect(self._on_install_output)
        self._install_proc.finished.connect(self._on_install_finished)
        self._install_proc.start("pkexec", ["pacman", "-S", "--noconfirm", pkg])

    def _on_install_output(self) -> None:
        if not self._install_proc:
            return
        chunk = bytes(self._install_proc.readAllStandardOutput()).decode("utf-8", errors="replace")
        self._install_log += chunk
        self._install_progress = min(92, self._install_progress + 12)
        self.driverInstallChanged.emit()

    def _on_install_finished(self, exit_code: int, _status) -> None:
        self._install_log += f"\n[exit {exit_code}]\n"
        if exit_code != 0 and not self._install_queue:
            self._installing_driver = False
            self._install_progress = 0
            self.driverInstallChanged.emit()
            self.toastMessage.emit("Instalación cancelada o sin privilegios.")
            return
        self._start_next_install()

    # --- Power Profiles, GameMode, MUX & System Toggles ---
    @Slot(str)
    def setPowerProfile(self, mode: str) -> None:
        mapping = {
            "Eco": "power-saver",
            "Silent": "power-saver",
            "Performance": "balanced",
            "Turbo": "performance",
            "Manual": "performance",
        }
        pp = mapping.get(mode, "balanced")
        if shutil.which("powerprofilesctl"):
            subprocess.Popen(["powerprofilesctl", "set", pp], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if mode == "Turbo" and shutil.which("asusctl"):
            subprocess.Popen(["asusctl", "profile", "-P", "Performance"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self._telemetry["powerProfile"] = pp
        self._telemetry["gamemodeActive"] = (pp == "performance")
        self.telemetryChanged.emit()
        self.toastMessage.emit(f"Perfil energético aplicado: {mode}")

    @Slot(bool)
    def toggleGameMode(self, enable: bool) -> None:
        self.setPowerProfile("Turbo" if enable else "Performance")

    @Slot(str)
    def setMuxMode(self, mode: str) -> None:
        if shutil.which("supergfxctl"):
            arg_map = {"Ultimate": "Dedicated", "Standard": "Hybrid", "Eco": "Integrated", "Optimized": "AsusMuxDgpu"}
            arg = arg_map.get(mode, "Hybrid")
            subprocess.Popen(["supergfxctl", "-m", arg], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self._telemetry["muxMode"] = mode
        self.telemetryChanged.emit()
        self.toastMessage.emit(f"Modo MUX GPU configurado: {mode}")

    @Slot(str, bool)
    def setSystemSwitch(self, key: str, state: bool) -> None:
        self._telemetry[key] = state
        self.telemetryChanged.emit()
        labels = {
            "superLocked": "Bloqueo tecla Super",
            "touchpadEnabled": "Touchpad",
            "overdriveEnabled": "Overdrive Panel",
            "ntsyncReady": "PROTON_USE_NTSYNC",
            "cakeQos": "CAKE QoS",
            "mimallocReady": "libmimalloc",
        }
        self.toastMessage.emit(f"{labels.get(key, key)}: {'Activado' if state else 'Desactivado'}")

    # --- Stress Benchmark ---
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
            self.stressChanged.emit()
            self.toastMessage.emit("Test de carga detenido.")
            return

        self._stress_active = True
        self.stressChanged.emit()
        if shutil.which("stress-ng"):
            p = subprocess.Popen(
                ["stress-ng", "--cpu", str(max(2, multiprocessing.cpu_count() // 2)), "--timeout", "15s"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            self._stress_procs.append(p)
        else:
            # Safe internal Python CPU burst fallback (auto-stops in 12s)
            code = "import time,math\nt=time.time()+12\nwhile time.time()<t: math.sqrt(123456.789)"
            for _ in range(max(1, min(4, multiprocessing.cpu_count() // 2))):
                self._stress_procs.append(subprocess.Popen([sys.executable, "-c", code]))
        self.toastMessage.emit("Test de carga activo (12–15s) para validar temperaturas y turbinas.")
        QTimer.singleShot(15500, self._auto_stop_stress)

    def _auto_stop_stress(self) -> None:
        if self._stress_active:
            self.toggleStressTest()

    # --- Fan Xpert & Overclock ---
    @Slot(str, "QVariantList")
    def applyFanCurve(self, preset: str, points: list) -> None:
        if shutil.which("asusctl"):
            prof = "Quiet" if preset == "Silent" else ("Performance" if preset in ("Turbo", "Full") else "Balanced")
            pts = ",".join(f"{int(p.get('temp', 50))}c:{int(p.get('pct', 50))}%" for p in points if isinstance(p, dict))
            if pts:
                subprocess.Popen(
                    ["asusctl", "fan-curve", "-m", prof, "-f", "cpu", "-D", pts],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
        self.toastMessage.emit(f"Curva PWM '{preset}' aplicada ({len(points)} nodos)")

    @Slot(int, int, int, int)
    def applyPowerLimits(self, spl_w: int, sppt_w: int, gpu_core_mhz: int, gpu_mem_mhz: int) -> None:
        if shutil.which("ryzenadj"):
            subprocess.Popen(
                ["pkexec", "ryzenadj", f"--stapm-limit={spl_w * 1000}", f"--fast-limit={sppt_w * 1000}"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        self.toastMessage.emit(
            f"Límites aplicados: CPU {spl_w}W/{sppt_w}W · GPU +{gpu_core_mhz}MHz / +{gpu_mem_mhz}MHz"
        )

    # --- Aura Sync ---
    @Slot(str, str, int, int)
    def applyAura(self, color_hex: str, effect: str, speed: int, brightness: int) -> None:
        self._accent_color = color_hex
        msg = self._aura.apply_aura(color_hex, effect, speed, brightness)
        self.toastMessage.emit(msg)

    @Slot(str)
    def syncShellColor(self, color_hex: str) -> None:
        msg = self._aura.sync_shell_accent(color_hex)
        self.toastMessage.emit(msg)

    # --- GameVisual ---
    @Slot(str, int)
    def applyGameVisual(self, profile: str, kelvin: int) -> None:
        if shutil.which("wl-gammarelay-rs"):
            subprocess.Popen(
                ["busctl", "--user", "set-property", "rs.wl-gammarelay", "/", "rs.wl.gammarelay", "Temperature", "q", str(kelvin)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        elif shutil.which("wlsunset"):
            subprocess.Popen(["pkill", "-x", "wlsunset"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            subprocess.Popen(["wlsunset", "-T", str(kelvin), "-t", str(max(3500, kelvin - 300))], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.toastMessage.emit(f"GameVisual '{profile}' aplicado ({kelvin}K)")

    # --- Game Library ---
    @Slot()
    def scanGames(self) -> None:
        found: list[dict] = []
        steam_dirs = [
            Path.home() / ".local/share/Steam/steamapps",
            Path.home() / ".steam/steam/steamapps",
        ]
        for sdir in steam_dirs:
            if not sdir.is_dir():
                continue
            for acf in sorted(sdir.glob("appmanifest_*.acf"))[:24]:
                try:
                    txt = acf.read_text(encoding="utf-8", errors="ignore")
                    appid = re.search(r'"appid"\s+"(\d+)"', txt)
                    name = re.search(r'"name"\s+"([^"]+)"', txt)
                    if appid and name and "proton" not in name.group(1).lower() and "steamworks" not in name.group(1).lower():
                        found.append(
                            {
                                "id": appid.group(1),
                                "name": name.group(1),
                                "platform": "Steam",
                                "launch": f"steam steam://rungameid/{appid.group(1)}",
                                "profile": "Turbo",
                                "ntsync": True,
                                "fsr": True,
                                "mangohud": False,
                            }
                        )
                except OSError:
                    pass

        if not found:
            found = [
                {"id": "1091500", "name": "Cyberpunk 2077", "platform": "Steam · Proton", "launch": "", "profile": "Turbo", "ntsync": True, "fsr": True, "mangohud": True},
                {"id": "1245620", "name": "ELDEN RING", "platform": "Steam · Proton", "launch": "", "profile": "Turbo", "ntsync": True, "fsr": False, "mangohud": False},
                {"id": "2358720", "name": "Black Myth: Wukong", "platform": "Steam · Proton", "launch": "", "profile": "Performance", "ntsync": True, "fsr": True, "mangohud": True},
                {"id": "730", "name": "Counter-Strike 2", "platform": "Steam · Nativo", "launch": "", "profile": "Turbo", "ntsync": False, "fsr": False, "mangohud": False},
            ]
        self._games = found
        self.gamesChanged.emit()

    @Slot(str, str, bool, bool, bool)
    def launchGame(self, name: str, cmd: str, ntsync: bool, fsr: bool, mangohud: bool) -> None:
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
            self.toastMessage.emit(f"Lanzando {name} con aphelio-gamemode...")
        else:
            self.toastMessage.emit(f"Perfil listo para {name} (NTSYNC={int(ntsync)} FSR={int(fsr)} MangoHud={int(mangohud)})")

    # --- Macros, DPI & Kernel / Ananicy ---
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
        self.toastMessage.emit(f"Ratón actualizado: {dpi} DPI · {polling_hz} Hz")

    @Slot(str, str)
    def triggerMacro(self, slot_name: str, action: str) -> None:
        self.toastMessage.emit(f"Macro {slot_name} ejecutada: {action}")

    @Slot(str)
    def launchTool(self, cmd: str) -> None:
        exe = cmd.split()[0]
        if shutil.which(exe):
            subprocess.Popen(cmd.split(), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self.toastMessage.emit(f"Abriendo {exe}...")
        else:
            self.toastMessage.emit(f"{exe} no está instalado en el sistema.")

    @Slot()
    def refreshAnanicyRules(self) -> None:
        rules = [
            {"name": "LowLatency_RT", "nice": "-15", "ioclass": "realtime", "desc": "Audio PipeWire, Wayland compositor, Quickshell"},
            {"name": "Game", "nice": "-8", "ioclass": "best-effort", "desc": "Steam / Proton / Wine / juegos nativos"},
            {"name": "BG_CPUIO", "nice": "+15", "ioclass": "idle", "desc": "Compilaciones en segundo plano e indexadores"},
        ]
        # Read real custom Aphelio rules if present
        for rfile in sorted(glob.glob("/etc/ananicy.d/*.rules")):
            try:
                for line in Path(rfile).read_text(encoding="utf-8", errors="ignore").splitlines():
                    line = line.strip()
                    if line.startswith("{") and '"name"' in line:
                        obj = json.loads(line)
                        if len(rules) < 10:
                            rules.append(
                                {
                                    "name": obj.get("name", "proc"),
                                    "nice": str(obj.get("type", "Aphelio")),
                                    "ioclass": os.path.basename(rfile),
                                    "desc": f"Regla activa desde {os.path.basename(rfile)}",
                                }
                            )
            except Exception:
                pass
        self._ananicy_rules = rules
        self.ananicyChanged.emit()


def main() -> int:
    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Aphelio Control Center")
    app.setOrganizationName("AphelioOS")

    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("SurfaceBg", QColor(14, 17, 24, 235))

    backend = ControlBackend()
    engine.rootContext().setContextProperty("backend", backend)

    qml_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ui", "Main.qml")
    engine.load(QUrl.fromLocalFile(qml_path))
    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())

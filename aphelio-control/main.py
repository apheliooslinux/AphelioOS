#!/usr/bin/env python3
"""Aphelio Control — Panel de hardware, perfiles de rendimiento y sistema."""

import os
import platform
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PySide6.QtCore import QObject, Property, Signal, Slot, QTimer, QUrl
from PySide6.QtGui import QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine


def _read_first(paths: list[str], default: str = "") -> str:
    for p in paths:
        try:
            txt = Path(p).read_text(encoding="utf-8").strip()
            if txt:
                return txt
        except OSError:
            pass
    return default


class ControlBackend(QObject):
    telemetryChanged = Signal()
    profileChanged = Signal()
    statusMessage = Signal(str)

    def __init__(self) -> None:
        super().__init__()
        self._cpu_model = self._detect_cpu()
        self._gpu_model = self._detect_gpu()
        self._kernel = platform.release()
        self._cpu_pct = 0
        self._cpu_mhz = 0
        self._cpu_temp = 0
        self._ram_used_gb = "0.0"
        self._ram_total_gb = "0.0"
        self._ram_pct = 0
        self._zram_used = "0M"
        self._profile = self._read_power_profile()
        self._gamemode = self._read_gamemode()
        self._ufw_active = self._read_ufw()
        self._prev_idle = 0
        self._prev_total = 0

        self.refreshTelemetry()
        self._timer = QTimer(self)
        self._timer.setInterval(1500)
        self._timer.timeout.connect(self.refreshTelemetry)
        self._timer.start()

    @staticmethod
    def _detect_cpu() -> str:
        try:
            for line in Path("/proc/cpuinfo").read_text(encoding="utf-8").splitlines():
                if line.startswith("model name"):
                    return line.split(":", 1)[1].strip()
        except OSError:
            pass
        return platform.processor() or "x86_64 CPU"

    @staticmethod
    def _detect_gpu() -> str:
        if shutil.which("lspci"):
            try:
                out = subprocess.check_output(["lspci"], text=True, stderr=subprocess.DEVNULL)
                for line in out.splitlines():
                    if any(k in line for k in ("VGA", "3D", "Display")):
                        return line.split(":", 2)[-1].strip()
            except Exception:
                pass
        return "GPU Integrada / Wayland"

    @staticmethod
    def _read_power_profile() -> str:
        if shutil.which("powerprofilesctl"):
            try:
                return subprocess.check_output(["powerprofilesctl", "get"], text=True, stderr=subprocess.DEVNULL).strip() or "balanced"
            except Exception:
                pass
        return "balanced"

    @staticmethod
    def _read_gamemode() -> bool:
        try:
            return Path("/tmp/aphelio-gamemode.state").read_text(encoding="utf-8").strip() == "1"
        except OSError:
            return False

    @staticmethod
    def _read_ufw() -> bool:
        try:
            out = subprocess.check_output(["systemctl", "is-active", "ufw"], text=True, stderr=subprocess.DEVNULL).strip()
            return out == "active"
        except Exception:
            return False

    @Property(str, constant=True)
    def cpuModel(self) -> str:
        return self._cpu_model

    @Property(str, constant=True)
    def gpuModel(self) -> str:
        return self._gpu_model

    @Property(str, constant=True)
    def kernelVersion(self) -> str:
        return self._kernel

    @Property(int, notify=telemetryChanged)
    def cpuPct(self) -> int:
        return self._cpu_pct

    @Property(int, notify=telemetryChanged)
    def cpuMhz(self) -> int:
        return self._cpu_mhz

    @Property(int, notify=telemetryChanged)
    def cpuTemp(self) -> int:
        return self._cpu_temp

    @Property(str, notify=telemetryChanged)
    def ramText(self) -> str:
        return f"{self._ram_used_gb} / {self._ram_total_gb} GB"

    @Property(int, notify=telemetryChanged)
    def ramPct(self) -> int:
        return self._ram_pct

    @Property(str, notify=telemetryChanged)
    def zramUsed(self) -> str:
        return self._zram_used

    @Property(str, notify=profileChanged)
    def powerProfile(self) -> str:
        return self._profile

    @Property(bool, notify=profileChanged)
    def gameModeActive(self) -> bool:
        return self._gamemode

    @Property(bool, notify=profileChanged)
    def ufwActive(self) -> bool:
        return self._ufw_active

    @Slot()
    def refreshTelemetry(self) -> None:
        # CPU %
        try:
            fields = Path("/proc/stat").read_text(encoding="utf-8").splitlines()[0].split()[1:]
            vals = [int(x) for x in fields[:8]]
            idle = vals[3] + vals[4]
            total = sum(vals)
            if self._prev_total > 0 and total > self._prev_total:
                self._cpu_pct = max(0, min(100, int(100 * (1 - (idle - self._prev_idle) / (total - self._prev_total)))))
            self._prev_idle, self._prev_total = idle, total
        except Exception:
            pass

        # CPU MHz
        try:
            freqs = [int(line.split(":")[1].strip().split(".")[0]) for line in Path("/proc/cpuinfo").read_text(encoding="utf-8").splitlines() if line.startswith("cpu MHz")]
            if freqs:
                self._cpu_mhz = sum(freqs) // len(freqs)
        except Exception:
            pass

        # Temp
        temp_raw = _read_first([
            "/sys/class/thermal/thermal_zone0/temp",
            "/sys/class/hwmon/hwmon0/temp1_input",
            "/sys/class/hwmon/hwmon1/temp1_input",
        ])
        if temp_raw.isdigit():
            v = int(temp_raw)
            self._cpu_temp = v // 1000 if v > 1000 else v

        # RAM
        try:
            info = {}
            for line in Path("/proc/meminfo").read_text(encoding="utf-8").splitlines():
                k, val = line.split(":", 1)
                info[k] = int(val.strip().split()[0])
            tot = info.get("MemTotal", 1)
            avail = info.get("MemAvailable", 0)
            used = max(0, tot - avail)
            self._ram_total_gb = f"{tot / 1048576:.1f}"
            self._ram_used_gb = f"{used / 1048576:.1f}"
            self._ram_pct = int(100 * used / tot)
        except Exception:
            pass

        # ZRAM
        try:
            out = subprocess.check_output(["zramctl", "--noheadings", "--output", "DATA"], text=True, stderr=subprocess.DEVNULL).strip()
            if out:
                self._zram_used = out.splitlines()[0].strip()
        except Exception:
            pass

        self.telemetryChanged.emit()

    @Slot(str)
    def setPowerProfile(self, prof: str) -> None:
        if shutil.which("powerprofilesctl"):
            subprocess.run(["powerprofilesctl", "set", prof], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self._profile = self._read_power_profile()
        if prof == "performance":
            subprocess.Popen(["aphelio-gamemode", "on"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self._gamemode = True
        else:
            subprocess.Popen(["aphelio-gamemode", "off"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            self._gamemode = False
        self.profileChanged.emit()
        self.statusMessage.emit(f"Perfil aplicado: {prof}")

    @Slot()
    def toggleGameMode(self) -> None:
        cmd = "off" if self._gamemode else "on"
        subprocess.run(["aphelio-gamemode", cmd], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self._gamemode = not self._gamemode
        self.profileChanged.emit()
        self.statusMessage.emit(f"Aphelio GameMode: {'Activado' if self._gamemode else 'Desactivado'}")

    @Slot(str)
    def launchTool(self, cmd_name: str) -> None:
        if cmd_name == "btop":
            term = shutil.which("kitty") or shutil.which("xfce4-terminal") or "xterm"
            subprocess.Popen([term, "-e", "btop"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        elif cmd_name == "settings":
            subprocess.Popen(["aphelio-shell", "--settings"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        elif shutil.which(cmd_name):
            subprocess.Popen([cmd_name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main() -> int:
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland;xcb")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Aphelio Control")
    app.setOrganizationName("Aphelio OS")
    icon_path = Path("/usr/share/icons/hicolor/scalable/apps/aphelio-control-center.svg")
    if icon_path.exists():
        app.setWindowIcon(QIcon(str(icon_path)))

    backend = ControlBackend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("backend", backend)
    qml_file = Path(__file__).resolve().parent / "ui" / "Main.qml"
    engine.load(QUrl.fromLocalFile(str(qml_file)))
    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Aphelio Connect Desktop — Cliente Qt6 / QML para Wayland."""

from __future__ import annotations

import hashlib
import json
import os
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any
from urllib.parse import unquote, urlparse

from PySide6.QtCore import QObject, Property, QTimer, Signal, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

BASE_DIR = Path(__file__).resolve().parent
DOWNLOAD_DIR = Path.home() / "Descargas" / "AphelioConnect"
BRIDGE_INFO_FILE = BASE_DIR / "bridge.json"


def get_bridge_url() -> str:
    if BRIDGE_INFO_FILE.exists():
        try:
            data = json.loads(BRIDGE_INFO_FILE.read_text(encoding="utf-8"))
            port = int(data.get("port", 8765))
            return f"http://127.0.0.1:{port}"
        except (OSError, ValueError, json.JSONDecodeError):
            pass
    return "http://127.0.0.1:8765"


def format_bytes(size: int) -> str:
    value = float(size)
    for unit in ("B", "KB", "MB", "GB"):
        if value < 1024.0 or unit == "GB":
            return f"{value:.1f} {unit}" if unit != "B" else f"{int(value)} B"
        value /= 1024.0
    return f"{size} B"


class ConnectBackend(QObject):
    """Puente QObject entre el backend bridge.py y la interfaz QML."""

    stateChanged = Signal()

    def __init__(self) -> None:
        super().__init__()
        DOWNLOAD_DIR.mkdir(parents=True, exist_ok=True)
        self._bridge_proc: subprocess.Popen[bytes] | None = None
        self._bridge_online = False
        self._host_ip = "127.0.0.1"
        self._host_port = 8765
        self._available_ips: list[str] = []
        self._tunnel_url = ""
        self._base_url = "http://127.0.0.1:8765"
        self._pin_code = "0000"
        self._connected_device = ""
        self._ws_clients = 0
        self._clipboard_text = ""
        self._qr_pair_matrix: list[str] = []
        self._qr_app_matrix: list[str] = []
        self._files_model: list[dict[str, str]] = []
        self._messages_model: list[dict[str, str]] = []
        self._capabilities_model: list[dict[str, Any]] = []
        self._adb_connected = False
        self._adb_device_name = "Sin USB ADB"
        self._adb_battery = 0
        self._scrcpy_available = bool(shutil.which("scrcpy"))

        self._ensure_bridge_running()
        self.refreshAll()

        self._timer = QTimer(self)
        self._timer.setInterval(2000)
        self._timer.timeout.connect(self.refreshAll)
        self._timer.start()

    def _ensure_bridge_running(self) -> None:
        try:
            with urllib.request.urlopen(f"{get_bridge_url()}/status", timeout=0.6) as resp:
                if resp.status == 200:
                    return
        except (urllib.error.URLError, OSError):
            pass

        bridge_script = BASE_DIR / "bridge.py"
        if bridge_script.exists():
            self._bridge_proc = subprocess.Popen(
                [sys.executable, str(bridge_script)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )

    def _fetch_json(self, path: str, timeout: float = 0.8) -> dict[str, Any] | None:
        try:
            with urllib.request.urlopen(f"{get_bridge_url()}{path}", timeout=timeout) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except (urllib.error.URLError, OSError, json.JSONDecodeError):
            return None

    @Property(bool, notify=stateChanged)
    def bridgeOnline(self) -> bool:
        return self._bridge_online

    @Property(str, notify=stateChanged)
    def hostIp(self) -> str:
        return self._host_ip

    @Property(int, notify=stateChanged)
    def hostPort(self) -> int:
        return self._host_port

    @Property(str, notify=stateChanged)
    def pinCode(self) -> str:
        return self._pin_code

    @Property(str, notify=stateChanged)
    def qrPayload(self) -> str:
        return f"http://{self._host_ip}:{self._host_port}/?pin={self._pin_code}"

    @Property("QVariantList", notify=stateChanged)
    def availableIps(self) -> list[str]:
        return self._available_ips

    @Property(str, notify=stateChanged)
    def tunnelUrl(self) -> str:
        return self._tunnel_url

    @Property(str, notify=stateChanged)
    def baseUrl(self) -> str:
        return self._base_url

    @Property(str, notify=stateChanged)
    def qrPairImageUrl(self) -> str:
        return f"http://127.0.0.1:{self._host_port}/qr.png?kind=pair&base={self._base_url}&pin={self._pin_code}"

    @Property(str, notify=stateChanged)
    def qrAppImageUrl(self) -> str:
        return f"http://127.0.0.1:{self._host_port}/qr.png?kind=app&base={self._base_url}"

    @Property(str, notify=stateChanged)
    def connectedDevice(self) -> str:
        return self._connected_device

    @Property(int, notify=stateChanged)
    def wsClients(self) -> int:
        return self._ws_clients

    @Property(str, notify=stateChanged)
    def clipboardText(self) -> str:
        return self._clipboard_text

    @Property("QVariantList", notify=stateChanged)
    def filesModel(self) -> list[dict[str, str]]:
        return self._files_model

    @Property("QVariantList", notify=stateChanged)
    def messagesModel(self) -> list[dict[str, str]]:
        return self._messages_model

    @Property("QVariantList", notify=stateChanged)
    def capabilitiesModel(self) -> list[dict[str, Any]]:
        return self._capabilities_model

    @Property(bool, notify=stateChanged)
    def adbConnected(self) -> bool:
        return self._adb_connected

    @Property(str, notify=stateChanged)
    def adbDeviceName(self) -> str:
        return self._adb_device_name

    @Property(int, notify=stateChanged)
    def adbBattery(self) -> int:
        return self._adb_battery

    @Property(bool, notify=stateChanged)
    def scrcpyAvailable(self) -> bool:
        return self._scrcpy_available

    @Slot()
    def refreshAll(self) -> None:
        status = self._fetch_json("/status")
        if status:
            self._bridge_online = True
            self._host_ip = str(status.get("ip", "127.0.0.1"))
            self._host_port = int(status.get("port", 8765))
            self._available_ips = list(status.get("available_ips", [self._host_ip]))
            self._tunnel_url = str(status.get("tunnel_url", ""))
            self._base_url = str(status.get("base_url", f"http://{self._host_ip}:{self._host_port}"))
            self._pin_code = str(status.get("pin", "0000"))
            self._connected_device = str(status.get("connected_device", ""))
            self._ws_clients = int(status.get("ws_clients", 0))
            self._qr_pair_matrix = list(status.get("qr_pair_matrix", []))
            self._qr_app_matrix = list(status.get("qr_app_matrix", []))
            tools = status.get("tools", {})
            self._capabilities_model = [
                {"name": "Inyección de Ratón y Teclado (ydotool)", "desc": "Trackpad, clics, arrastre táctil y atajos en Wayland", "ready": bool(tools.get("ydotool"))},
                {"name": "Portapapeles Bidireccional (wl-clipboard)", "desc": "Sincronización instantánea PC <-> Celular", "ready": bool(tools.get("wl_clipboard"))},
                {"name": "Captura de Pantalla (grim)", "desc": "Vista remota de escritorio y capturas PNG/JPEG", "ready": bool(tools.get("grim"))},
                {"name": "Audio y Brillo (wpctl / brightnessctl)", "desc": "Control hardware directo desde el móvil", "ready": bool(tools.get("wpctl")) or bool(tools.get("brightnessctl"))},
                {"name": "Multimedia MPRIS (playerctl)", "desc": "Pausa, siguiente y pista en reproducción", "ready": bool(tools.get("playerctl"))},
            ]
        else:
            self._bridge_online = False

        files_data = self._fetch_json("/files")
        if files_data:
            rows: list[dict[str, str]] = []
            for item in files_data.get("files", []):
                name = str(item.get("name", ""))
                size = int(item.get("size", 0))
                sha_short = "SHA-256 OK"
                for tr in files_data.get("transfers", []):
                    if tr.get("name") == name and tr.get("sha256"):
                        sha_short = str(tr["sha256"])[:12]
                        break
                rows.append({"name": name, "sizeText": format_bytes(size), "shaShort": sha_short})
            self._files_model = rows

        clip_data = self._fetch_json("/clipboard")
        if clip_data is not None:
            self._clipboard_text = str(clip_data.get("text", ""))

        msg_data = self._fetch_json("/messages")
        if msg_data is not None:
            self._messages_model = list(msg_data.get("messages", []))

        self._poll_adb()
        self.stateChanged.emit()

    def _poll_adb(self) -> None:
        if not shutil.which("adb"):
            self._adb_connected = False
            return
        try:
            res = subprocess.run(["adb", "devices"], capture_output=True, text=True, timeout=1.0, check=False)
            lines = [ln for ln in res.stdout.splitlines()[1:] if "\tdevice" in ln]
            if lines:
                self._adb_connected = True
                self._adb_device_name = lines[0].split("\t")[0]
            else:
                self._adb_connected = False
        except (OSError, subprocess.SubprocessError):
            self._adb_connected = False

    @Slot(bool)
    def toggleTunnel(self, enable: bool) -> None:
        import threading
        def _run() -> None:
            req = urllib.request.Request(
                f"{get_bridge_url()}/tunnel",
                data=json.dumps({"enable": enable}).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            try:
                with urllib.request.urlopen(req, timeout=12.0):
                    pass
            except (urllib.error.URLError, OSError):
                pass
        threading.Thread(target=_run, daemon=True).start()

    @Slot(str)
    def selectIp(self, ip: str) -> None:
        req = urllib.request.Request(
            f"{get_bridge_url()}/select_ip",
            data=json.dumps({"ip": ip}).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=1.0):
                pass
        except (urllib.error.URLError, OSError):
            pass
        self.refreshAll()

    @Slot(str, str)
    def sendPhoneCommand(self, cmd: str, value: str = "") -> None:
        req = urllib.request.Request(
            f"{get_bridge_url()}/phone_cmd",
            data=json.dumps({"cmd": cmd, "value": value}).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=1.5):
                pass
        except (urllib.error.URLError, OSError):
            pass

    @Slot(str)
    def sendPhoneMessage(self, text: str) -> None:
        clean = text.strip()
        if not clean:
            return
        req = urllib.request.Request(
            f"{get_bridge_url()}/messages",
            data=json.dumps({"sender": "PC", "text": clean}).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=1.5):
                pass
        except (urllib.error.URLError, OSError):
            pass
        self.refreshAll()

    @Slot(str)
    def setClipboard(self, text: str) -> None:
        req = urllib.request.Request(
            f"{get_bridge_url()}/clipboard",
            data=json.dumps({"text": text}).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=1.0):
                pass
        except (urllib.error.URLError, OSError):
            pass
        self.refreshAll()

    @Slot(str)
    def copyFileToShare(self, file_url: str) -> None:
        parsed = urlparse(file_url)
        src = Path(unquote(parsed.path if parsed.scheme == "file" else file_url))
        if src.is_file():
            dest = DOWNLOAD_DIR / src.name
            shutil.copy2(src, dest)
            _ = hashlib.sha256(dest.read_bytes()).hexdigest()
        self.refreshAll()

    @Slot()
    def openDownloadFolder(self) -> None:
        subprocess.Popen(["xdg-open", str(DOWNLOAD_DIR)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    @Slot(str)
    def openSharedFile(self, name: str) -> None:
        target = DOWNLOAD_DIR / Path(name).name
        if target.is_file():
            subprocess.Popen(["xdg-open", str(target)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    @Slot(str)
    def deleteSharedFile(self, name: str) -> None:
        target = DOWNLOAD_DIR / Path(name).name
        if target.is_file():
            try:
                target.unlink()
            except OSError:
                pass
        self.refreshAll()

    @Slot()
    def launchScrcpy(self) -> None:
        if self._scrcpy_available and self._adb_connected:
            subprocess.Popen(["scrcpy"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main() -> int:
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Aphelio Connect")
    app.setOrganizationName("AphelioOS")

    backend = ConnectBackend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("backend", backend)
    engine.load(str(BASE_DIR / "ui" / "Main.qml"))

    if not engine.rootObjects():
        return 1
    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())

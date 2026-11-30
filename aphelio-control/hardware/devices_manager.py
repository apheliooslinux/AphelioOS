"""Real Linux hardware & peripheral scanner for Aphelio Control Center."""

from __future__ import annotations

import glob
import os
import re
import shutil
import subprocess
from dataclasses import dataclass, asdict


DRIVER_TABLE: list[dict] = [
    {"match": ("asus", "rog", "tuf"), "kind": "laptop-kbd", "pkg": "asusctl"},
    {"match": ("logitech", "razer", "steelseries", "corsair", "glorious", "pulsar", "g502", "deathadder", "mouse", "tablet"), "kind": "mouse", "pkg": "libratbag"},
    {"match": ("qmk", "via", "keychron", "wooting", "ducky", "epomaker"), "kind": "ext-kbd", "pkg": "qmk-udev-rules"},
    {"match": ("keyboard", "teclado", "lenovo", "calliope", "at translated"), "kind": "ext-kbd", "pkg": "usbhid"},
    {"match": ("hyperx", "cloud", "arctis", "headset", "dac", "fiio", "audio", "sennheiser"), "kind": "headset", "pkg": "headsetcontrol"},
    {"match": ("dualsense", "dualshock", "xbox", "8bitdo", "gamepad", "controller", "joystick"), "kind": "gamepad", "pkg": "dualsensectl"},
    {"match": ("openrgb", "argb", "aura", "led", "mystic", "rgb"), "kind": "strip", "pkg": "openrgb"},
]

PARAM_BY_KIND = {
    "laptop-kbd": ("Brillo Teclado", 90, "%"),
    "mouse": ("Sensibilidad DPI", 1600, "DPI"),
    "ext-kbd": ("Polling Rate", 1000, "Hz"),
    "strip": ("Intensidad LED", 85, "%"),
    "headset": ("Volumen Salida", 75, "%"),
    "ram": ("Canales SMBus", 100, "%"),
    "gamepad": ("Fuerza Gatillos", 75, "%"),
    "gpu": ("Límite Reloj", 100, "%"),
}


@dataclass
class DeviceCard:
    id: str
    kind: str
    name: str
    brand: str
    connection: str
    busPath: str
    usbId: str
    zones: str
    battery: int | None
    firmware: str
    driverPkg: str
    driverVer: str
    status: str  # installed | missing
    progress: int
    auraSupported: bool
    synced: bool
    color: str
    effect: str
    customParamLabel: str
    customParamVal: int
    customParamUnit: str

    def to_dict(self) -> dict:
        return asdict(self)


class DevicesManager:
    """Scans real physical Linux peripherals cleanly with zero duplicates or VM clutter."""

    def __init__(self) -> None:
        self._installed_cache: set[str] = set()

    def _refresh_pacman_cache(self) -> None:
        try:
            out = subprocess.check_output(
                ["pacman", "-Qq"], text=True, stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2.0
            )
            self._installed_cache = {line.strip() for line in out.splitlines() if line.strip()}
        except Exception:
            self._installed_cache = set()

    def _is_pkg_installed(self, pkg: str) -> bool:
        if not pkg or pkg in ("usbhid", "acpi", "libinput", "pipewire"):
            return True
        if pkg in self._installed_cache:
            return True
        return shutil.which(pkg) is not None

    @staticmethod
    def _run_quick(cmd: list[str], timeout: float = 1.2) -> str:
        try:
            return subprocess.check_output(
                cmd, text=True, stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=timeout
            )
        except Exception:
            return ""

    @staticmethod
    def _classify(desc: str) -> tuple[str, str]:
        low = desc.lower()
        for rule in DRIVER_TABLE:
            if any(tok in low for tok in rule["match"]):
                return rule["kind"], rule["pkg"]
        return "strip", "openrgb"

    @staticmethod
    def _make_card(
        dev_id: str,
        kind: str,
        name: str,
        brand: str,
        connection: str,
        bus_path: str,
        usb_id: str,
        zones: str,
        battery: int | None,
        firmware: str,
        driver_pkg: str,
        installed: bool,
        accent: str,
        aura_supported: bool = False,
    ) -> dict:
        lbl, val, unit = PARAM_BY_KIND.get(kind, ("Nivel", 80, "%"))
        return DeviceCard(
            id=dev_id,
            kind=kind,
            name=name,
            brand=brand,
            connection=connection,
            busPath=bus_path,
            usbId=usb_id,
            zones=zones,
            battery=battery,
            firmware=firmware,
            driverPkg=driver_pkg,
            driverVer="kernel/pacman",
            status="installed" if installed else "missing",
            progress=100 if installed else 0,
            auraSupported=aura_supported,
            synced=aura_supported,
            color=accent,
            effect="wave",
            customParamLabel=lbl,
            customParamVal=val,
            customParamUnit=unit,
        ).to_dict()

    def scan_devices(self, accent_color: str = "#38bdf8") -> list[dict]:
        self._refresh_pacman_cache()
        devices: list[dict] = []
        seen_names: set[str] = set()

        # 1. Inspect lsusb first so we know if ASUS N-KEY (0b05:19b6) is present & collect real USB peripherals
        usb_entries: list[tuple[str, str, str, str]] = []
        has_asus_nkey = False
        asus_nkey_id = ""
        internal_usb_skip = (
            "root hub", "linux foundation", "hub", "foxconn", "hon hai", "mediatek",
            "realtek", "broadcom", "qualcomm", "bluetooth", "wireless_device",
            "camera", "webcam", "integrated rate matching", "card reader",
        )
        if shutil.which("lsusb"):
            out = self._run_quick(["lsusb"])
            for line in out.splitlines():
                low_line = line.lower()
                if any(s in low_line for s in internal_usb_skip):
                    continue
                m = re.search(r"Bus\s+(\d+)\s+Device\s+(\d+):\s+ID\s+([0-9a-fA-F:]+)\s+(.*)", line)
                if not m:
                    continue
                bus_n, dev_n, usbid, name = m.groups()
                name = name.strip()
                if not name:
                    continue
                if usbid.lower() == "0b05:19b6" or "n-key" in name.lower():
                    has_asus_nkey = True
                    asus_nkey_id = usbid
                    continue  # Merge into single laptop host card below
                usb_entries.append((bus_n, dev_n, usbid, name))

        # 2. Host Chassis / Laptop Keyboard + Underglow Bar
        product = "Portátil / Equipo Linux"
        vendor = "DMI / ACPI"
        for dmi in ("/sys/class/dmi/id/product_name", "/sys/class/dmi/id/board_name"):
            try:
                val = open(dmi, encoding="utf-8", errors="ignore").read().strip()
                if val and val.lower() not in ("to be filled by o.e.m.",):
                    product = val.split("_")[0][:36]
                    break
            except OSError:
                pass
        try:
            v = open("/sys/class/dmi/id/sys_vendor", encoding="utf-8", errors="ignore").read().strip()
            if v:
                vendor = v[:28]
        except OSError:
            pass

        leds = sorted(glob.glob("/sys/class/leds/*kbd*") + glob.glob("/sys/class/leds/*rgb*"))
        has_asus = has_asus_nkey or "asus" in product.lower() or "rog" in product.lower() or os.path.exists("/sys/devices/platform/asus-nb-wmi")
        host_pkg = "asusctl" if has_asus else "acpi"
        host_name = f"{product} · Teclado & Barra LED" if (has_asus or leds) else product
        devices.append(
            self._make_card(
                dev_id="dev-host-chassis",
                kind="laptop-kbd",
                name=host_name[:46],
                brand=f"{vendor} · Integrado",
                connection="ACPI WMI · Aura ROG" if has_asus else "ACPI / DMI",
                bus_path=leds[0] if leds else "/sys/class/dmi/id",
                usb_id=asus_nkey_id if asus_nkey_id else "DMI:HOST",
                zones="Teclado RGB + Barra LED Base" if has_asus else (f"{len(leds)} zonas LED" if leds else "Chasis principal"),
                battery=None,
                firmware="asusd" if has_asus else "ACPI",
                driver_pkg=host_pkg,
                installed=self._is_pkg_installed(host_pkg),
                accent=accent_color,
                aura_supported=bool(leds) or has_asus,
            )
        )
        seen_names.add(host_name.lower())

        # 3. Real USB Peripherals from lsusb (non-internal, non-N-KEY)
        hidraws = sorted(glob.glob("/dev/hidraw*"))
        found_usb_kbd_or_mouse = False
        for idx, (bus_n, dev_n, usbid, name) in enumerate(usb_entries):
            if name.lower() in seen_names:
                continue
            kind, pkg = self._classify(name)
            if kind in ("mouse", "ext-kbd"):
                found_usb_kbd_or_mouse = True
            seen_names.add(name.lower())
            bpath = hidraws[idx % len(hidraws)] if hidraws else f"/dev/bus/usb/{bus_n}/{dev_n}"
            is_qemu_hid = "qemu" in name.lower()
            is_rgb_usb = not is_qemu_hid and any(
                tok in name.lower()
                for tok in ("asus", "rog", "tuf", "logitech", "razer", "steelseries", "corsair", "glorious", "qmk", "keychron", "wooting", "rgb", "aura")
            )
            devices.append(
                self._make_card(
                    dev_id=f"usb-{usbid}-{idx}",
                    kind=kind,
                    name=name[:46],
                    brand=f"USB {bus_n}:{dev_n}",
                    connection=f"USB HID · {usbid}",
                    bus_path=bpath,
                    usb_id=usbid,
                    zones="RGB / HID" if is_rgb_usb else "USB HID",
                    battery=None,
                    firmware="usbhid",
                    driver_pkg="usbhid" if is_qemu_hid else pkg,
                    installed=True if is_qemu_hid else self._is_pkg_installed(pkg),
                    accent=accent_color,
                    aura_supported=is_rgb_usb,
                )
            )

        # 4. Evdev input fallback ONLY when no USB keyboard/mouse was found (e.g. inside QEMU VM)
        if not found_usb_kbd_or_mouse:
            for ev in sorted(glob.glob("/sys/class/input/event*"))[:10]:
                npath = os.path.join(ev, "device", "name")
                try:
                    ename = open(npath, encoding="utf-8", errors="ignore").read().strip()
                except OSError:
                    continue
                low = ename.lower()
                if not ename or any(
                    skip in low
                    for skip in ("power button", "sleep button", "pc speaker", "video bus", "lid switch", "consumer control", "system control", "touchpad", "trackpad")
                ):
                    continue
                if not any(k in low for k in ("keyboard", "mouse", "tablet", "at translated", "ps/2")):
                    continue
                if ename.lower() in seen_names:
                    continue
                seen_names.add(ename.lower())
                is_kbd = "keyboard" in low or "at translated" in low
                kind = "ext-kbd" if is_kbd else "mouse"
                ev_name = os.path.basename(ev)
                devices.append(
                    self._make_card(
                        dev_id=f"input-{ev_name}",
                        kind=kind,
                        name=ename[:46],
                        brand="Linux evdev / libinput",
                        connection=f"Input · /dev/input/{ev_name}",
                        bus_path=f"/dev/input/{ev_name}",
                        usb_id="EVDEV",
                        zones="libinput",
                        battery=None,
                        firmware="evdev",
                        driver_pkg="libinput",
                        installed=True,
                        accent=accent_color,
                    )
                )

        # 5. PipeWire Audio Outputs — ONLY external USB DACs or Bluetooth headsets (skip onboard PCI audio)
        if shutil.which("pactl"):
            pw = self._run_quick(["pactl", "list", "short", "sinks"])
            for idx, line in enumerate(pw.splitlines()):
                cols = line.split("\t")
                if len(cols) >= 2:
                    sname = cols[1].strip()
                    low_s = sname.lower()
                    if "usb" not in low_s and "bluez" not in low_s:
                        continue
                    pretty = "Audio · " + sname.split(".")[-1].replace("-", " ").replace("_", " ").title()
                    if pretty.lower() not in seen_names:
                        seen_names.add(pretty.lower())
                        devices.append(
                            self._make_card(
                                dev_id=f"pw-sink-{idx}",
                                kind="headset",
                                name=pretty[:46],
                                brand="PipeWire USB/BT",
                                connection="PipeWire · Audio Externo",
                                bus_path=f"pipewire:{sname[:28]}",
                                usb_id="PW:EXT",
                                zones="DAC / Auriculares",
                                battery=None,
                                firmware="PipeWire",
                                driver_pkg="headsetcontrol",
                                installed=True,
                                accent=accent_color,
                            )
                        )

        # 6. Real Gamepads (/dev/input/js* — skip keyboard Consumer Control fake joysticks)
        for js in sorted(glob.glob("/dev/input/js*"))[:4]:
            base = os.path.basename(js)
            js_name = ""
            try:
                npath = f"/sys/class/input/{base}/device/name"
                if os.path.exists(npath):
                    js_name = open(npath, encoding="utf-8", errors="ignore").read().strip()
            except OSError:
                pass
            low_js = js_name.lower()
            if not js_name or any(s in low_js for s in ("keyboard", "consumer control", "system control", "mouse", "touchpad", "chicony")):
                continue
            if low_js not in seen_names:
                seen_names.add(low_js)
                devices.append(
                    self._make_card(
                        dev_id=f"gamepad-{base}",
                        kind="gamepad",
                        name=js_name[:46],
                        brand="HID / evdev",
                        connection=f"Gamepad · /dev/input/{base}",
                        bus_path=f"/dev/input/{base}",
                        usb_id="INPUT:JS",
                        zones="Vibración + Control",
                        battery=None,
                        firmware="joydev",
                        driver_pkg="dualsensectl",
                        installed=self._is_pkg_installed("dualsensectl"),
                        accent=accent_color,
                    )
                )

        # 7. Real Bluetooth Connected Devices
        if shutil.which("bluetoothctl"):
            bt = self._run_quick(["bluetoothctl", "devices", "Connected"])
            for line in bt.splitlines():
                parts = line.split(" ", 2)
                if len(parts) == 3 and parts[0] == "Device":
                    mac, bname = parts[1], parts[2].strip()
                    if bname.lower() in seen_names:
                        continue
                    kind, pkg = self._classify(bname)
                    seen_names.add(bname.lower())
                    devices.append(
                        self._make_card(
                            dev_id=f"bt-{mac}",
                            kind=kind,
                            name=bname[:46],
                            brand="Bluetooth LE",
                            connection=f"Bluetooth · {mac}",
                            bus_path=f"bluez:{mac}",
                            usb_id=mac,
                            zones="Inalámbrico",
                            battery=None,
                            firmware="bluez",
                            driver_pkg=pkg,
                            installed=self._is_pkg_installed(pkg),
                            accent=accent_color,
                        )
                    )

        return devices

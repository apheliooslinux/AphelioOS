"""Universal peripheral scanner & Arch/Aphelio driver manager (HTML schema)."""

from __future__ import annotations

import glob
import os
import re
import shutil
import subprocess
from dataclasses import dataclass, asdict


DRIVER_TABLE: list[dict] = [
    {"match": ("asus", "rog", "tuf"), "kind": "laptop-kbd", "pkg": "asusctl"},
    {"match": ("logitech", "razer", "steelseries", "corsair", "glorious", "pulsar", "g502", "deathadder"), "kind": "mouse", "pkg": "libratbag"},
    {"match": ("qmk", "via", "keychron", "wooting", "ducky", "epomaker", "keyboard", "teclado"), "kind": "ext-kbd", "pkg": "qmk-udev-rules"},
    {"match": ("hyperx", "cloud", "arctis", "headset", "dac", "fiio", "audio", "sennheiser"), "kind": "headset", "pkg": "headsetcontrol"},
    {"match": ("dualsense", "dualshock", "xbox", "8bitdo", "gamepad", "controller", "joystick"), "kind": "gamepad", "pkg": "dualsensectl"},
    {"match": ("openrgb", "argb", "aura", "led", "mystic", "rgb"), "kind": "strip", "pkg": "openrgb"},
    {"match": ("smbus", "i2c", "dram", "spd", "ddr"), "kind": "ram", "pkg": "i2c-tools"},
    {"match": ("nvidia",), "kind": "gpu", "pkg": "nvidia-open-dkms"},
]


PARAM_BY_KIND = {
    "laptop-kbd": ("Brillo Teclado", 90, "%"),
    "mouse": ("Sensibilidad DPI", 1600, "DPI"),
    "ext-kbd": ("Polling Rate", 1000, "Hz"),
    "strip": ("Intensidad Ambilight", 85, "%"),
    "headset": ("Volumen DAC", 75, "%"),
    "ram": ("Velocidad Hub PWM", 55, "%"),
    "gamepad": ("Fuerza Gatillos", 75, "%"),
    "gpu": ("Brillo Soporte", 100, "%"),
}


@dataclass
class DeviceCard:
    id: str
    kind: str  # laptop-kbd | mouse | ext-kbd | strip | headset | ram | gamepad | gpu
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
    synced: bool
    color: str
    effect: str
    customParamLabel: str
    customParamVal: int
    customParamUnit: str

    def to_dict(self) -> dict:
        return asdict(self)


class DevicesManager:
    """Scans real Linux buses (DMI, sysfs/leds, lsusb, i2c, js*, PipeWire, bluetooth, OpenRGB)."""

    def __init__(self) -> None:
        self._installed_cache: set[str] = set()

    def _refresh_pacman_cache(self) -> None:
        try:
            out = subprocess.check_output(["pacman", "-Qq"], text=True, stderr=subprocess.DEVNULL, timeout=3)
            self._installed_cache = {line.strip() for line in out.splitlines() if line.strip()}
        except Exception:
            self._installed_cache = set()

    def _is_pkg_installed(self, pkg: str) -> bool:
        if not pkg:
            return True
        if pkg in self._installed_cache:
            return True
        if shutil.which(pkg) is not None:
            return True
        return False

    @staticmethod
    def _classify(desc: str) -> tuple[str, str]:
        low = desc.lower()
        for rule in DRIVER_TABLE:
            if any(tok in low for tok in rule["match"]):
                return rule["kind"], rule["pkg"]
        if "mouse" in low or "ratón" in low:
            return "mouse", "libratbag"
        if "keyboard" in low or "kbd" in low:
            return "ext-kbd", "qmk-udev-rules"
        if "headset" in low or "audio" in low or "analog" in low:
            return "headset", "headsetcontrol"
        if "controller" in low or "pad" in low:
            return "gamepad", "dualsensectl"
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
        driver_pkg: str,
        installed: bool,
        accent: str,
    ) -> dict:
        lbl, val, unit = PARAM_BY_KIND.get(kind, ("Nivel LED", 80, "%"))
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
            firmware="Aphelio-HW",
            driverPkg=driver_pkg,
            driverVer="arch/aphelio",
            status="installed" if installed else "missing",
            progress=100 if installed else 0,
            synced=True,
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

        # 1. Host Chassis / Keyboard Backlight (/sys/class/leds/*)
        product = "Chasis & Teclado Aphelio"
        for dmi in ("/sys/class/dmi/id/product_name", "/sys/class/dmi/id/board_name"):
            try:
                val = open(dmi, encoding="utf-8", errors="ignore").read().strip()
                if val and val.lower() not in ("to be filled by o.e.m.",):
                    product = val[:42]
                    break
            except OSError:
                pass
        leds = sorted(glob.glob("/sys/class/leds/*kbd*") + glob.glob("/sys/class/leds/*rgb*"))
        has_asus = "asus" in product.lower() or os.path.exists("/sys/devices/platform/asus-nb-wmi")
        host_pkg = "asusctl" if has_asus else "openrgb"
        devices.append(
            self._make_card(
                dev_id="dev-kbd-int",
                kind="laptop-kbd",
                name=product,
                brand="ACPI / DMI Integrado",
                connection="ACPI WMI · Interno",
                bus_path=leds[0] if leds else "/sys/class/dmi/id",
                usb_id="DMI:HOST",
                zones=f"{len(leds)} zonas LED" if leds else "Chasis principal",
                battery=None,
                driver_pkg=host_pkg,
                installed=self._is_pkg_installed(host_pkg) or bool(leds),
                accent=accent_color,
            )
        )
        seen_names.add(product.lower())

        # 2. USB Peripherals (lsusb)
        hidraws = sorted(glob.glob("/dev/hidraw*"))
        if shutil.which("lsusb"):
            try:
                out = subprocess.check_output(["lsusb"], text=True, stderr=subprocess.DEVNULL, timeout=2.5)
                for idx, line in enumerate(out.splitlines()):
                    if "root hub" in line.lower() or "linux foundation" in line.lower():
                        continue
                    m = re.search(r"Bus\s+(\d+)\s+Device\s+(\d+):\s+ID\s+([0-9a-fA-F:]+)\s+(.*)", line)
                    if not m:
                        continue
                    bus_n, dev_n, usbid, name = m.groups()
                    name = name.strip()
                    if not name or "hub" in name.lower() or "virtual" in name.lower() or "qemu" in name.lower():
                        continue
                    if name.lower() in seen_names:
                        continue
                    kind, pkg = self._classify(name)
                    seen_names.add(name.lower())
                    bpath = hidraws[idx % len(hidraws)] if hidraws else f"/dev/bus/usb/{bus_n}/{dev_n}"
                    devices.append(
                        self._make_card(
                            dev_id=f"usb-{usbid}-{idx}",
                            kind=kind,
                            name=name[:46],
                            brand=f"USB {bus_n}:{dev_n}",
                            connection=f"USB HID · {usbid}",
                            bus_path=bpath,
                            usb_id=usbid,
                            zones="HIDRAW / USB",
                            battery=None,
                            driver_pkg=pkg,
                            installed=self._is_pkg_installed(pkg),
                            accent=accent_color,
                        )
                    )
            except Exception:
                pass

        # 3. I2C / SMBus (RAM RGB / PWM Hubs)
        i2c_nodes = sorted(glob.glob("/dev/i2c-*"))
        if i2c_nodes:
            devices.append(
                self._make_card(
                    dev_id="dev-ram-i2c",
                    kind="ram",
                    name=f"SMBus I2C & RAM RGB ({len(i2c_nodes)} buses)",
                    brand="I2C / SPD SMBus",
                    connection=f"I2C Bus · {i2c_nodes[0]}",
                    bus_path=i2c_nodes[0],
                    usb_id="SMBus:I2C",
                    zones="DIMM + Controladores",
                    battery=None,
                    driver_pkg="i2c-tools",
                    installed=self._is_pkg_installed("i2c-tools"),
                    accent=accent_color,
                )
            )

        # 4. Gamepads (/dev/input/js*)
        for js in sorted(glob.glob("/dev/input/js*"))[:4]:
            base = os.path.basename(js)
            js_name = f"Gamepad {base}"
            try:
                npath = f"/sys/class/input/{base}/device/name"
                if os.path.exists(npath):
                    js_name = open(npath, encoding="utf-8", errors="ignore").read().strip() or js_name
            except OSError:
                pass
            if js_name.lower() not in seen_names:
                seen_names.add(js_name.lower())
                devices.append(
                    self._make_card(
                        dev_id=f"gamepad-{base}",
                        kind="gamepad",
                        name=js_name[:46],
                        brand="HID / evdev",
                        connection="USB / BT HID",
                        bus_path=f"/dev/input/{base}",
                        usb_id="INPUT:JS",
                        zones="Vibración + LED",
                        battery=None,
                        driver_pkg="dualsensectl",
                        installed=self._is_pkg_installed("dualsensectl"),
                        accent=accent_color,
                    )
                )

        # 5. PipeWire Audio Outputs (pactl list short sinks)
        if shutil.which("pactl"):
            try:
                pw = subprocess.check_output(["pactl", "list", "short", "sinks"], text=True, stderr=subprocess.DEVNULL, timeout=1.5)
                for idx, line in enumerate(pw.splitlines()):
                    cols = line.split("\t")
                    if len(cols) >= 2:
                        sname = cols[1].strip()
                        if "dummy" in sname.lower() or "null" in sname.lower():
                            continue
                        pretty = "Audio PipeWire · " + sname.split(".")[-1].replace("-", " ").title()
                        if pretty.lower() not in seen_names:
                            seen_names.add(pretty.lower())
                            devices.append(
                                self._make_card(
                                    dev_id=f"pw-sink-{idx}",
                                    kind="headset",
                                    name=pretty[:46],
                                    brand="PipeWire · Baja Latencia",
                                    connection="PipeWire · Audio HD",
                                    bus_path=f"pipewire:{sname[:28]}",
                                    usb_id="PW:SINK",
                                    zones="DAC / Salida",
                                    battery=None,
                                    driver_pkg="headsetcontrol",
                                    installed=True,
                                    accent=accent_color,
                                )
                            )
                            break
            except Exception:
                pass

        # 6. Bluetooth Connected Devices
        if shutil.which("bluetoothctl"):
            try:
                bt = subprocess.check_output(["bluetoothctl", "devices", "Connected"], text=True, stderr=subprocess.DEVNULL, timeout=1.5)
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
                                battery=85,
                                driver_pkg=pkg,
                                installed=self._is_pkg_installed(pkg),
                                accent=accent_color,
                            )
                        )
            except Exception:
                pass

        # 7. OpenRGB Devices
        if shutil.which("openrgb"):
            try:
                orgb = subprocess.check_output(
                    ["openrgb", "--noautoconnect", "--list-devices"],
                    text=True,
                    stderr=subprocess.DEVNULL,
                    timeout=2,
                )
                for idx, line in enumerate(orgb.splitlines()):
                    if re.match(r"^\d+:", line.strip()):
                        dname = line.split(":", 1)[1].strip()
                        if dname and dname.lower() not in seen_names:
                            seen_names.add(dname.lower())
                            kind, _ = self._classify(dname)
                            devices.append(
                                self._make_card(
                                    dev_id=f"openrgb-{idx}",
                                    kind=kind,
                                    name=dname[:46],
                                    brand="OpenRGB SDK",
                                    connection="OpenRGB · 127.0.0.1:6742",
                                    bus_path="tcp://127.0.0.1:6742",
                                    usb_id="ORGB:SDK",
                                    zones="RGB Direccionable",
                                    battery=None,
                                    driver_pkg="openrgb",
                                    installed=True,
                                    accent=accent_color,
                                )
                            )
            except Exception:
                pass

        return devices

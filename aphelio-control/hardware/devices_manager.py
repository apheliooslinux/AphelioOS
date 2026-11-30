"""Universal peripheral scanner & Arch/Aphelio driver manager."""

from __future__ import annotations

import glob
import os
import re
import shutil
import subprocess
from dataclasses import dataclass, asdict


DRIVER_TABLE: list[dict] = [
    {
        "match": ("asus", "rog", "tuf"),
        "category": "laptop",
        "pkg": "asusctl",
        "driver_label": "asusctl + asus-nb-wmi",
    },
    {
        "match": ("logitech", "razer", "steelseries", "corsair", "glorious", "pulsar", "g502", "deathadder"),
        "category": "mouse",
        "pkg": "libratbag",
        "driver_label": "libratbag / ratbagd",
    },
    {
        "match": ("qmk", "via", "keychron", "wooting", "ducky", "epomaker", "keyboard", "teclado"),
        "category": "keyboard",
        "pkg": "qmk-udev-rules",
        "driver_label": "qmk-udev-rules + hidraw",
    },
    {
        "match": ("hyperx", "cloud", "arctis", "headset", "dac", "fiio", "audio", "sennheiser"),
        "category": "headset",
        "pkg": "headsetcontrol",
        "driver_label": "headsetcontrol + PipeWire",
    },
    {
        "match": ("dualsense", "dualshock", "xbox", "8bitdo", "gamepad", "controller", "joystick"),
        "category": "gamepad",
        "pkg": "dualsensectl",
        "driver_label": "dualsensectl + hid-playstation",
    },
    {
        "match": ("openrgb", "argb", "aura", "led", "mystic", "rgb"),
        "category": "argb",
        "pkg": "openrgb",
        "driver_label": "OpenRGB SDK + i2c-dev",
    },
    {
        "match": ("smbus", "i2c", "dram", "spd", "ddr"),
        "category": "ram",
        "pkg": "i2c-tools",
        "driver_label": "i2c-tools + ee1004",
    },
    {
        "match": ("nvidia",),
        "category": "gpu",
        "pkg": "nvidia-open-dkms",
        "driver_label": "nvidia-open-dkms",
    },
]


@dataclass
class DeviceItem:
    id: str
    name: str
    category: str  # laptop | mouse | keyboard | argb | headset | ram | gamepad
    bus: str
    battery: int  # -1 if wired / N/A
    aura_color: str
    driver_pkg: str
    driver_label: str
    driver_installed: bool
    aura_supported: bool
    detail: str = ""

    def to_dict(self) -> dict:
        return asdict(self)


class DevicesManager:
    """Scans real Linux hardware buses and checks Arch/Aphelio driver packages."""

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
    def _classify_usb(desc: str) -> tuple[str, str, str]:
        low = desc.lower()
        for rule in DRIVER_TABLE:
            if any(tok in low for tok in rule["match"]):
                return rule["category"], rule["pkg"], rule["driver_label"]
        if "mouse" in low or "ratón" in low:
            return "mouse", "libratbag", "libratbag / hidraw"
        if "keyboard" in low or "kbd" in low:
            return "keyboard", "qmk-udev-rules", "qmk-udev-rules"
        if "headset" in low or "audio" in low or "usb audio" in low:
            return "headset", "headsetcontrol", "headsetcontrol"
        if "controller" in low or "pad" in low:
            return "gamepad", "dualsensectl", "hidraw / evdev"
        return "argb", "openrgb", "OpenRGB SDK"

    def scan_devices(self, accent_color: str = "#38bdf8") -> list[dict]:
        self._refresh_pacman_cache()
        devices: list[DeviceItem] = []
        seen_names: set[str] = set()

        # 1. Host Chassis / Laptop / Desktop Board
        product = "Aphelio Workstation / Host"
        for dmi in ("/sys/class/dmi/id/product_name", "/sys/class/dmi/id/board_name"):
            try:
                val = open(dmi, encoding="utf-8", errors="ignore").read().strip()
                if val and val.lower() not in ("to be filled by o.e.m.", "standard pc (q35 + ich9, 2009)"):
                    product = val
                    break
            except OSError:
                pass
        leds = glob.glob("/sys/class/leds/*kbd*") + glob.glob("/sys/class/leds/*rgb*")
        has_asus = "asus" in product.lower() or os.path.exists("/sys/devices/platform/asus-nb-wmi")
        host_pkg = "asusctl" if has_asus else "openrgb"
        devices.append(
            DeviceItem(
                id="host-chassis",
                name=product,
                category="laptop",
                bus="ACPI WMI · sysfs/leds" if leds else "ACPI / DMI Host",
                battery=-1,
                aura_color=accent_color,
                driver_pkg=host_pkg,
                driver_label="asusctl + asus-nb-wmi" if has_asus else "sysfs / OpenRGB",
                driver_installed=self._is_pkg_installed(host_pkg) or bool(leds),
                aura_supported=True,
                detail=f"{len(leds)} zonas LED detectadas" if leds else "Chasis principal",
            )
        )
        seen_names.add(product.lower())

        # 2. USB Peripherals via lsusb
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
                    cat, pkg, drv_lbl = self._classify_usb(name)
                    seen_names.add(name.lower())
                    devices.append(
                        DeviceItem(
                            id=f"usb-{usbid}-{idx}",
                            name=name[:48],
                            category=cat,
                            bus=f"USB {bus_n}:{dev_n} · {usbid}",
                            battery=-1,
                            aura_color=accent_color,
                            driver_pkg=pkg,
                            driver_label=drv_lbl,
                            driver_installed=self._is_pkg_installed(pkg),
                            aura_supported=(cat in ("mouse", "keyboard", "argb", "headset")),
                            detail="Conectado por USB / hidraw",
                        )
                    )
            except Exception:
                pass

        # 3. I2C / SMBus (RAM RGB / PWM Hubs)
        i2c_nodes = sorted(glob.glob("/dev/i2c-*"))
        if i2c_nodes:
            devices.append(
                DeviceItem(
                    id="smbus-i2c",
                    name=f"Bus SMBus / I2C ({len(i2c_nodes)} canales)",
                    category="ram",
                    bus=f"{i2c_nodes[0]} · SMBus",
                    battery=-1,
                    aura_color=accent_color,
                    driver_pkg="i2c-tools",
                    driver_label="i2c-tools + i2c-dev",
                    driver_installed=self._is_pkg_installed("i2c-tools"),
                    aura_supported=True,
                    detail="Control de RAM RGB y hubs PWM",
                )
            )

        # 4. Gamepads (/dev/input/js*)
        js_nodes = sorted(glob.glob("/dev/input/js*"))
        for js in js_nodes[:4]:
            base = os.path.basename(js)
            js_name = f"Mando {base}"
            try:
                npath = f"/sys/class/input/{base}/device/name"
                if os.path.exists(npath):
                    js_name = open(npath, encoding="utf-8", errors="ignore").read().strip() or js_name
            except OSError:
                pass
            if js_name.lower() not in seen_names:
                seen_names.add(js_name.lower())
                devices.append(
                    DeviceItem(
                        id=f"gamepad-{base}",
                        name=js_name[:46],
                        category="gamepad",
                        bus=f"/dev/input/{base}",
                        battery=-1,
                        aura_color=accent_color,
                        driver_pkg="dualsensectl",
                        driver_label="hid-playstation / evdev",
                        driver_installed=self._is_pkg_installed("dualsensectl"),
                        aura_supported=True,
                        detail="Entrada de baja latencia",
                    )
                )

        # 5. Bluetooth connected devices
        if shutil.which("bluetoothctl"):
            try:
                bt = subprocess.check_output(
                    ["bluetoothctl", "devices", "Connected"], text=True, stderr=subprocess.DEVNULL, timeout=1.5
                )
                for line in bt.splitlines():
                    parts = line.split(" ", 2)
                    if len(parts) == 3 and parts[0] == "Device":
                        mac, bname = parts[1], parts[2].strip()
                        if bname.lower() in seen_names:
                            continue
                        cat, pkg, drv_lbl = self._classify_usb(bname)
                        seen_names.add(bname.lower())
                        devices.append(
                            DeviceItem(
                                id=f"bt-{mac}",
                                name=bname[:46],
                                category=cat,
                                bus=f"Bluetooth · {mac}",
                                battery=85,
                                aura_color=accent_color,
                                driver_pkg=pkg,
                                driver_label=drv_lbl,
                                driver_installed=self._is_pkg_installed(pkg),
                                aura_supported=False,
                                detail="Conectado inalámbricamente",
                            )
                        )
            except Exception:
                pass

        # 6. OpenRGB devices if daemon is active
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
                            devices.append(
                                DeviceItem(
                                    id=f"openrgb-{idx}",
                                    name=dname[:46],
                                    category="argb",
                                    bus="OpenRGB SDK · 127.0.0.1:6742",
                                    battery=-1,
                                    aura_color=accent_color,
                                    driver_pkg="openrgb",
                                    driver_label="OpenRGB SDK",
                                    driver_installed=True,
                                    aura_supported=True,
                                    detail="Sincronizable con Aura Sync",
                                )
                            )
            except Exception:
                pass

        return [d.to_dict() for d in devices]

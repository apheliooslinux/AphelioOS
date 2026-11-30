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
    {"match": ("qmk", "via", "keychron", "wooting", "ducky", "epomaker", "keyboard", "teclado", "at translated"), "kind": "ext-kbd", "pkg": "qmk-udev-rules"},
    {"match": ("hyperx", "cloud", "arctis", "headset", "dac", "fiio", "audio", "sennheiser", "pipewire", "hda"), "kind": "headset", "pkg": "headsetcontrol"},
    {"match": ("dualsense", "dualshock", "xbox", "8bitdo", "gamepad", "controller", "joystick"), "kind": "gamepad", "pkg": "dualsensectl"},
    {"match": ("openrgb", "argb", "aura", "led", "mystic", "rgb"), "kind": "strip", "pkg": "openrgb"},
    {"match": ("smbus", "i2c", "dram", "spd", "ddr"), "kind": "ram", "pkg": "i2c-tools"},
    {"match": ("nvidia",), "kind": "gpu", "pkg": "nvidia-open-dkms"},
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
    """Scans real Linux hardware buses with strict timeouts and zero fake devices."""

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
        if not pkg:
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

        # 1. Host Chassis / Motherboard (DMI + /sys/class/leds)
        product = "Placa Base / Chasis Linux"
        vendor = "DMI / ACPI"
        for dmi in ("/sys/class/dmi/id/product_name", "/sys/class/dmi/id/board_name"):
            try:
                val = open(dmi, encoding="utf-8", errors="ignore").read().strip()
                if val and val.lower() not in ("to be filled by o.e.m.",):
                    product = val[:44]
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
        has_asus = "asus" in product.lower() or os.path.exists("/sys/devices/platform/asus-nb-wmi")
        host_pkg = "asusctl" if has_asus else "acpi"
        devices.append(
            self._make_card(
                dev_id="dev-host-chassis",
                kind="laptop-kbd",
                name=product,
                brand=f"{vendor} · Sistema",
                connection="ACPI / DMI · Interno",
                bus_path=leds[0] if leds else "/sys/class/dmi/id",
                usb_id="DMI:HOST",
                zones=f"{len(leds)} zonas LED" if leds else "Chasis principal",
                battery=None,
                firmware="ACPI",
                driver_pkg=host_pkg,
                installed=True if not has_asus else self._is_pkg_installed("asusctl"),
                accent=accent_color,
                aura_supported=bool(leds) or has_asus,
            )
        )
        seen_names.add(product.lower())

        # 2. Real PCI GPU (lspci -k)
        if shutil.which("lspci"):
            lspci_out = self._run_quick(["lspci", "-k"])
            lines = lspci_out.splitlines()
            for i, line in enumerate(lines):
                if any(k in line for k in ("VGA compatible controller", "3D controller", "Display controller")):
                    slot = line.split()[0]
                    desc = re.sub(r"\[.*?\]", "", line.split(":", 2)[-1]).strip()
                    drv = "kernel-drm"
                    for sub in lines[i + 1 : i + 4]:
                        if "Kernel driver in use:" in sub:
                            drv = sub.split(":", 1)[1].strip()
                            break
                    is_nv = "nvidia" in desc.lower()
                    pkg = "nvidia-open-dkms" if is_nv else drv
                    inst = self._is_pkg_installed("nvidia-open-dkms") if is_nv else (drv != "kernel-drm")
                    devices.append(
                        self._make_card(
                            dev_id=f"pci-gpu-{slot}",
                            kind="gpu",
                            name=desc[:46],
                            brand=f"PCIe {slot} · {drv}",
                            connection=f"PCIe · {drv}",
                            bus_path="/sys/class/drm/card0",
                            usb_id=f"PCI:{slot}",
                            zones="Mesa / DRM / Wayland",
                            battery=None,
                            firmware=drv,
                            driver_pkg=pkg,
                            installed=inst,
                            accent=accent_color,
                        )
                    )
                    seen_names.add(desc.lower())
                    break

        # 3. Real USB Devices (lsusb)
        hidraws = sorted(glob.glob("/dev/hidraw*"))
        if shutil.which("lsusb"):
            out = self._run_quick(["lsusb"])
            for idx, line in enumerate(out.splitlines()):
                if "root hub" in line.lower() or "linux foundation" in line.lower():
                    continue
                m = re.search(r"Bus\s+(\d+)\s+Device\s+(\d+):\s+ID\s+([0-9a-fA-F:]+)\s+(.*)", line)
                if not m:
                    continue
                bus_n, dev_n, usbid, name = m.groups()
                name = name.strip()
                if not name or "hub" in name.lower():
                    continue
                if name.lower() in seen_names:
                    continue
                kind, pkg = self._classify(name)
                seen_names.add(name.lower())
                bpath = hidraws[idx % len(hidraws)] if hidraws else f"/dev/bus/usb/{bus_n}/{dev_n}"
                is_qemu_hid = "qemu" in name.lower()
                is_rgb_usb = not is_qemu_hid and any(
                    tok in name.lower()
                    for tok in ("asus", "rog", "tuf", "logitech", "razer", "steelseries", "corsair", "glorious", "qmk", "keychron", "wooting", "rgb", "aura", "n-key")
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
                        zones="RGB / HID" if is_rgb_usb else "usbhid / hidraw",
                        battery=None,
                        firmware="usbhid",
                        driver_pkg="usbhid" if is_qemu_hid else pkg,
                        installed=True if is_qemu_hid else self._is_pkg_installed(pkg),
                        accent=accent_color,
                        aura_supported=is_rgb_usb,
                    )
                )

        # 4. Real Input Devices (/sys/class/input/event*) if not already covered
        for ev in sorted(glob.glob("/sys/class/input/event*"))[:10]:
            npath = os.path.join(ev, "device", "name")
            try:
                ename = open(npath, encoding="utf-8", errors="ignore").read().strip()
            except OSError:
                continue
            low = ename.lower()
            if not ename or any(skip in low for skip in ("power button", "sleep button", "pc speaker", "video bus", "lid switch")):
                continue
            if not any(k in low for k in ("keyboard", "mouse", "touchpad", "trackpad", "tablet", "razer", "logitech", "at translated", "ps/2")):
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

        # 5. Real PipeWire Audio Sinks (pactl)
        if shutil.which("pactl"):
            pw = self._run_quick(["pactl", "list", "short", "sinks"])
            for idx, line in enumerate(pw.splitlines()):
                cols = line.split("\t")
                if len(cols) >= 2:
                    sname = cols[1].strip()
                    if "dummy" in sname.lower() or "null" in sname.lower():
                        continue
                    pretty = "Audio · " + sname.split(".")[-1].replace("-", " ").replace("_", " ").title()
                    if pretty.lower() not in seen_names:
                        seen_names.add(pretty.lower())
                        devices.append(
                            self._make_card(
                                dev_id=f"pw-sink-{idx}",
                                kind="headset",
                                name=pretty[:46],
                                brand="PipeWire · Baja Latencia",
                                connection="PipeWire · Audio",
                                bus_path=f"pipewire:{sname[:28]}",
                                usb_id="PW:SINK",
                                zones="DAC / Salida",
                                battery=None,
                                firmware="PipeWire",
                                driver_pkg="pipewire",
                                installed=True,
                                accent=accent_color,
                            )
                        )
                        break

        # 6. Real I2C / SMBus (/dev/i2c-*)
        i2c_nodes = sorted(glob.glob("/dev/i2c-*"))
        if i2c_nodes:
            devices.append(
                self._make_card(
                    dev_id="dev-ram-i2c",
                    kind="ram",
                    name=f"Bus SMBus / I2C ({len(i2c_nodes)} canales)",
                    brand="I2C / SMBus Kernel",
                    connection=f"I2C Bus · {i2c_nodes[0]}",
                    bus_path=i2c_nodes[0],
                    usb_id="SMBus:I2C",
                    zones="Sensores / RAM RGB",
                    battery=None,
                    firmware="i2c-dev",
                    driver_pkg="i2c-tools",
                    installed=self._is_pkg_installed("i2c-tools"),
                    accent=accent_color,
                )
            )

        # 7. Real Gamepads (/dev/input/js*)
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
                        connection=f"Gamepad · /dev/input/{base}",
                        bus_path=f"/dev/input/{base}",
                        usb_id="INPUT:JS",
                        zones="Controlador",
                        battery=None,
                        firmware="joydev",
                        driver_pkg="dualsensectl",
                        installed=self._is_pkg_installed("dualsensectl"),
                        accent=accent_color,
                    )
                )

        # 8. Real Bluetooth Connected Devices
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

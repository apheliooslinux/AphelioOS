"""Real-time Linux hardware telemetry reader for Aphelio Control Center."""

from __future__ import annotations

import glob
import json
import os
import re
import shutil
import subprocess
import time
from dataclasses import dataclass, field


@dataclass
class TelemetrySnapshot:
    cpu_model: str = "CPU x86_64"
    cpu_pct: int = 0
    cpu_mhz: int = 0
    cpu_temp: int = 0
    cpu_volt_mv: int = 0
    cpu_watts: float = 0.0
    cpu_cores_mhz: list[int] = field(default_factory=list)
    cpu_fan_rpm: int = 0
    nvme_read_mb: int = 0

    gpu_name: str = "GPU Integrada / Wayland"
    gpu_vendor: str = "unknown"
    gpu_pct: int = 0
    gpu_temp: int = 0
    gpu_mhz: int = 0
    gpu_watts: float = 0.0
    gpu_vram_used_mb: int = 0
    gpu_vram_total_mb: int = 0
    gpu_fan_rpm: int = 0

    ram_used_gb: float = 0.0
    ram_total_gb: float = 0.0
    ram_pct: int = 0
    zram_used_mb: int = 0
    zram_total_mb: int = 0

    kernel: str = ""
    is_bore: bool = False
    power_profile: str = "balanced"
    mux_mode: str = "Standard"
    gamemode_active: bool = False
    cake_qos: bool = True
    ntsync_ready: bool = False
    mimalloc_ready: bool = False
    super_locked: bool = False
    touchpad_enabled: bool = True
    overdrive_enabled: bool = False

    def to_dict(self) -> dict:
        cores = list(self.cpu_cores_mhz[:8])
        while len(cores) < 8:
            cores.append(self.cpu_mhz)
        badge_map = {"nvidia": "NVIDIA · DKMS", "amd": "AMD · RADV", "intel": "Intel · Iris", "virtio": "Wayland · VirGL"}
        vram_lbl = f"{self.gpu_vram_used_mb}/{self.gpu_vram_total_mb}M" if self.gpu_vram_total_mb > 0 else "Wayland"
        kshort = self.kernel.split("-")[0] if self.kernel else "aphelio"
        return {
            "cpuModel": self.cpu_model,
            "cpuPct": self.cpu_pct,
            "cpuUsage": self.cpu_pct,
            "cpuMhz": self.cpu_mhz,
            "cpuTemp": self.cpu_temp,
            "cpuVolt": self.cpu_volt_mv,
            "cpuWatts": round(self.cpu_watts, 1),
            "cores": cores,
            "cpuCoresMhz": self.cpu_cores_mhz[:16],
            "cpuFanRpm": self.cpu_fan_rpm,
            "fanCpuRpm": self.cpu_fan_rpm,
            "nvmeReadMb": self.nvme_read_mb,
            "gpuName": self.gpu_name,
            "gpuVendor": self.gpu_vendor,
            "gpuBadge": badge_map.get(self.gpu_vendor, "Wayland · DRM"),
            "vramLabel": vram_lbl,
            "gpuPct": self.gpu_pct,
            "gpuUsage": self.gpu_pct,
            "gpuTemp": self.gpu_temp,
            "gpuMhz": self.gpu_mhz,
            "gpuWatts": round(self.gpu_watts, 1),
            "gpuVramUsedMb": self.gpu_vram_used_mb,
            "gpuVramTotalMb": self.gpu_vram_total_mb,
            "gpuFanRpm": self.gpu_fan_rpm,
            "fanGpuRpm": self.gpu_fan_rpm,
            "ramUsedGb": round(self.ram_used_gb, 1),
            "ramTotalGb": round(self.ram_total_gb, 1),
            "ramPct": self.ram_pct,
            "zramUsedMb": self.zram_used_mb,
            "zramTotalMb": self.zram_total_mb,
            "kernel": self.kernel,
            "kernelShort": kshort,
            "isBore": self.is_bore,
            "powerProfile": self.power_profile,
            "muxMode": self.mux_mode,
            "gamemodeActive": self.gamemode_active,
            "cakeQos": self.cake_qos,
            "ntsyncReady": self.ntsync_ready,
            "mimallocReady": self.mimalloc_ready,
            "superLocked": self.super_locked,
            "touchpadEnabled": self.touchpad_enabled,
            "overdriveEnabled": self.overdrive_enabled,
        }


class TelemetryReader:
    """Reads /proc, /sys/class/hwmon, cpufreq, drm, nvidia-smi, and Aphelio OS state."""

    def __init__(self) -> None:
        self._prev_cpu: tuple[int, int] | None = None
        self._prev_rapl: tuple[float, float] | None = None
        self._prev_disk: tuple[float, int] | None = None
        self._cpu_model = self._detect_cpu_model()
        self._gpu_static = self._detect_gpu_static()
        self._kernel = self._read_kernel()
        self._has_nvidia_smi = shutil.which("nvidia-smi") is not None
        self._has_sensors = shutil.which("sensors") is not None
        self._has_powerprofiles = shutil.which("powerprofilesctl") is not None
        self._has_supergfx = shutil.which("supergfxctl") is not None
        self._last_slow_poll = 0.0
        self._cached_profile = "balanced"
        self._cached_mux = "Standard"

    @staticmethod
    def _read_text(path: str) -> str:
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                return f.read().strip()
        except OSError:
            return ""

    def _detect_cpu_model(self) -> str:
        raw = self._read_text("/proc/cpuinfo")
        for line in raw.splitlines():
            if line.lower().startswith("model name"):
                model = line.split(":", 1)[1].strip()
                model = re.sub(r"\(R\)|\(TM\)|CPU|Processor|with Radeon Graphics", "", model, flags=re.I)
                return " ".join(model.split()) or "CPU x86_64"
        return "CPU x86_64"

    def _detect_gpu_static(self) -> tuple[str, str]:
        try:
            out = subprocess.check_output(["lspci"], text=True, timeout=2)
            for line in out.splitlines():
                if any(k in line for k in ("VGA", "3D controller", "Display controller")):
                    desc = line.split(":", 2)[-1].strip()
                    desc = re.sub(r"\[.*?\]", "", desc).strip()
                    low = desc.lower()
                    if "nvidia" in low:
                        return desc, "nvidia"
                    if "amd" in low or "radeon" in low or "ati" in low:
                        return desc, "amd"
                    if "intel" in low:
                        return desc, "intel"
                    return desc, "virtio"
        except Exception:
            pass
        return "GPU Wayland", "unknown"

    def _read_kernel(self) -> str:
        try:
            return os.uname().release
        except Exception:
            return "linux-aphelio"

    def _read_cpu_pct(self) -> int:
        line = self._read_text("/proc/stat").splitlines()[0]
        parts = [int(x) for x in line.split()[1:9]]
        idle = parts[3] + (parts[4] if len(parts) > 4 else 0)
        total = sum(parts)
        if self._prev_cpu is None:
            self._prev_cpu = (total, idle)
            return 0
        pt, pi = self._prev_cpu
        self._prev_cpu = (total, idle)
        dt = total - pt
        di = idle - pi
        return max(0, min(100, int(round((dt - di) * 100 / dt)))) if dt > 0 else 0

    def _read_cpu_freqs(self) -> tuple[int, list[int]]:
        freqs: list[int] = []
        for path in sorted(glob.glob("/sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq")):
            val = self._read_text(path)
            if val.isdigit():
                freqs.append(int(val) // 1000)
        if not freqs:
            raw = self._read_text("/proc/cpuinfo")
            for line in raw.splitlines():
                if line.lower().startswith("cpu mhz"):
                    try:
                        freqs.append(int(float(line.split(":", 1)[1].strip())))
                    except ValueError:
                        pass
        avg = int(sum(freqs) / len(freqs)) if freqs else 0
        return avg, freqs

    def _read_cpu_watts_rapl(self) -> float:
        energy_path = "/sys/class/powercap/intel-rapl:0/energy_uj"
        val = self._read_text(energy_path)
        if not val.isdigit():
            return 0.0
        now = time.monotonic()
        uj = float(val)
        if self._prev_rapl is None:
            self._prev_rapl = (now, uj)
            return 0.0
        pt, pe = self._prev_rapl
        self._prev_rapl = (now, uj)
        dt = now - pt
        if dt <= 0 or uj < pe:
            return 0.0
        return round((uj - pe) / 1_000_000.0 / dt, 1)

    def _read_hwmon(self) -> tuple[int, int, int, int, int]:
        """Returns (cpu_temp, cpu_fan_rpm, gpu_temp_hwmon, gpu_fan_rpm, cpu_volt_mv)."""
        cpu_temp = 0
        cpu_fan = 0
        gpu_temp = 0
        gpu_fan = 0
        cpu_volt = 0

        for hw in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
            name = self._read_text(os.path.join(hw, "name")).lower()
            is_cpu = any(k in name for k in ("k10temp", "coretemp", "zenpower", "acpitz", "asus"))
            is_gpu = any(k in name for k in ("amdgpu", "nvidia", "nouveau", "radeon"))

            for tfile in sorted(glob.glob(os.path.join(hw, "temp*_input"))):
                raw = self._read_text(tfile)
                if raw.isdigit():
                    c = int(raw) // 1000
                    if 10 <= c <= 125:
                        if is_gpu and gpu_temp == 0:
                            gpu_temp = c
                        elif is_cpu and cpu_temp == 0:
                            cpu_temp = c
                        elif cpu_temp == 0:
                            cpu_temp = c

            for ffile in sorted(glob.glob(os.path.join(hw, "fan*_input"))):
                raw = self._read_text(ffile)
                if raw.isdigit():
                    rpm = int(raw)
                    if is_gpu and gpu_fan == 0:
                        gpu_fan = rpm
                    elif cpu_fan == 0:
                        cpu_fan = rpm
                    elif gpu_fan == 0:
                        gpu_fan = rpm

            if is_cpu and cpu_volt == 0:
                for vfile in sorted(glob.glob(os.path.join(hw, "in*_input"))):
                    raw = self._read_text(vfile)
                    if raw.isdigit():
                        mv = int(raw)
                        if 400 <= mv <= 1650:
                            cpu_volt = mv
                            break

        if cpu_temp == 0 and self._has_sensors:
            try:
                out = subprocess.check_output(["sensors", "-j"], text=True, stderr=subprocess.DEVNULL, timeout=1.5)
                data = json.loads(out)
                for chip, vals in data.items():
                    if isinstance(vals, dict):
                        for k, v in vals.items():
                            if isinstance(v, dict):
                                for subk, subv in v.items():
                                    if subk.endswith("_input") and "temp" in subk and isinstance(subv, (int, float)):
                                        if 10 <= subv <= 125 and cpu_temp == 0:
                                            cpu_temp = int(subv)
            except Exception:
                pass

        return cpu_temp, cpu_fan, gpu_temp, gpu_fan, cpu_volt

    def _read_nvme_mb_s(self) -> int:
        raw = self._read_text("/proc/diskstats")
        sectors = 0
        for line in raw.splitlines():
            cols = line.split()
            if len(cols) >= 10:
                dev = cols[2]
                if dev.startswith(("nvme", "sd", "vd")) and not dev[-1].isdigit():
                    if cols[5].isdigit():
                        sectors += int(cols[5])
                elif dev.startswith("nvme") and dev.endswith("n1") and cols[5].isdigit():
                    sectors += int(cols[5])
        now = time.monotonic()
        if self._prev_disk is None:
            self._prev_disk = (now, sectors)
            return 0
        pt, ps = self._prev_disk
        self._prev_disk = (now, sectors)
        dt = now - pt
        if dt <= 0 or sectors < ps:
            return 0
        return max(0, int(round((sectors - ps) * 512 / (1024 * 1024) / dt)))

    def _read_gpu_live(self, hwmon_temp: int, hwmon_fan: int) -> tuple[int, int, int, float, int, int, int]:
        """Returns (gpu_pct, gpu_temp, gpu_mhz, gpu_watts, vram_used, vram_total, fan_rpm)."""
        if self._has_nvidia_smi:
            try:
                out = subprocess.check_output(
                    [
                        "nvidia-smi",
                        "--query-gpu=utilization.gpu,temperature.gpu,clocks.gr,power.draw,memory.used,memory.total,fan.speed",
                        "--format=csv,noheader,nounits",
                    ],
                    text=True,
                    stderr=subprocess.DEVNULL,
                    timeout=1.5,
                ).strip()
                if out:
                    parts = [p.strip() for p in out.splitlines()[0].split(",")]
                    def _f(idx: int) -> float:
                        try:
                            return float(parts[idx])
                        except (IndexError, ValueError):
                            return 0.0
                    pct = int(_f(0))
                    temp = int(_f(1))
                    mhz = int(_f(2))
                    watts = _f(3)
                    v_used = int(_f(4))
                    v_tot = int(_f(5))
                    fan_pct = int(_f(6))
                    rpm = hwmon_fan if hwmon_fan > 0 else (fan_pct * 38 if fan_pct > 0 else 0)
                    return pct, temp, mhz, watts, v_used, v_tot, rpm
            except Exception:
                pass

        # AMD/Intel sysfs DRM fallback
        for dev in sorted(glob.glob("/sys/class/drm/card[0-9]*/device")):
            busy = self._read_text(os.path.join(dev, "gpu_busy_percent"))
            vram_u = self._read_text(os.path.join(dev, "mem_info_vram_used"))
            vram_t = self._read_text(os.path.join(dev, "mem_info_vram_total"))
            if busy.isdigit() or vram_t.isdigit():
                pct = int(busy) if busy.isdigit() else 0
                vu = int(vram_u) // (1024 * 1024) if vram_u.isdigit() else 0
                vt = int(vram_t) // (1024 * 1024) if vram_t.isdigit() else 0
                return pct, hwmon_temp, 0, 0.0, vu, vt, hwmon_fan

        return 0, hwmon_temp, 0, 0.0, 0, 0, hwmon_fan

    def _read_memory(self) -> tuple[float, float, int, int, int]:
        meminfo = self._read_text("/proc/meminfo")
        vals: dict[str, int] = {}
        for line in meminfo.splitlines():
            if ":" in line:
                k, rest = line.split(":", 1)
                num = rest.strip().split()[0]
                if num.isdigit():
                    vals[k] = int(num)
        tot_kb = vals.get("MemTotal", 0)
        avail_kb = vals.get("MemAvailable", tot_kb)
        used_kb = max(0, tot_kb - avail_kb)
        tot_gb = tot_kb / (1024 * 1024)
        used_gb = used_kb / (1024 * 1024)
        pct = int(round(used_kb * 100 / tot_kb)) if tot_kb else 0

        z_used, z_tot = 0, 0
        mm_stat = self._read_text("/sys/block/zram0/mm_stat")
        if mm_stat:
            cols = mm_stat.split()
            if len(cols) >= 2 and cols[0].isdigit() and cols[1].isdigit():
                z_used = int(cols[1]) // (1024 * 1024)
                z_tot = int(cols[0]) // (1024 * 1024)
        if z_tot == 0:
            ds = self._read_text("/sys/block/zram0/disksize")
            if ds.isdigit():
                z_tot = int(ds) // (1024 * 1024)
        return used_gb, tot_gb, pct, z_used, z_tot

    def _poll_slow_state(self) -> None:
        now = time.monotonic()
        if now - self._last_slow_poll < 4.0:
            return
        self._last_slow_poll = now
        if self._has_powerprofiles:
            try:
                self._cached_profile = subprocess.check_output(
                    ["powerprofilesctl", "get"], text=True, stderr=subprocess.DEVNULL, timeout=1.5
                ).strip() or "balanced"
            except Exception:
                pass
        if self._has_supergfx:
            try:
                self._cached_mux = subprocess.check_output(
                    ["supergfxctl", "-g"], text=True, stderr=subprocess.DEVNULL, timeout=1.5
                ).strip() or "Standard"
            except Exception:
                pass

    def sample(self) -> TelemetrySnapshot:
        self._poll_slow_state()
        cpu_pct = self._read_cpu_pct()
        cpu_mhz, cores_mhz = self._read_cpu_freqs()
        cpu_watts = self._read_cpu_watts_rapl()
        cpu_temp, cpu_fan, gpu_hw_temp, gpu_hw_fan, cpu_volt = self._read_hwmon()
        gpu_pct, gpu_temp, gpu_mhz, gpu_watts, vu, vt, gpu_fan = self._read_gpu_live(gpu_hw_temp, gpu_hw_fan)
        ram_u, ram_t, ram_pct, z_u, z_t = self._read_memory()
        nvme_mb = self._read_nvme_mb_s()

        return TelemetrySnapshot(
            cpu_model=self._cpu_model,
            cpu_pct=cpu_pct,
            cpu_mhz=cpu_mhz,
            cpu_temp=cpu_temp,
            cpu_volt_mv=cpu_volt,
            cpu_watts=cpu_watts,
            cpu_cores_mhz=cores_mhz,
            cpu_fan_rpm=cpu_fan,
            nvme_read_mb=nvme_mb,
            gpu_name=self._gpu_static[0],
            gpu_vendor=self._gpu_static[1],
            gpu_pct=gpu_pct,
            gpu_temp=gpu_temp,
            gpu_mhz=gpu_mhz,
            gpu_watts=gpu_watts,
            gpu_vram_used_mb=vu,
            gpu_vram_total_mb=vt,
            gpu_fan_rpm=gpu_fan,
            ram_used_gb=ram_u,
            ram_total_gb=ram_t,
            ram_pct=ram_pct,
            zram_used_mb=z_u,
            zram_total_mb=z_t,
            kernel=self._kernel,
            is_bore=("aphelio" in self._kernel.lower() or "bore" in self._kernel.lower()),
            power_profile=self._cached_profile,
            mux_mode=self._cached_mux,
            gamemode_active=(self._cached_profile == "performance"),
            cake_qos=True,
            ntsync_ready=os.path.exists("/dev/ntsync"),
            mimalloc_ready=os.path.exists("/usr/lib/libmimalloc.so"),
        )

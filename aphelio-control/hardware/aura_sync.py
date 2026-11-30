"""Aura Sync RGB controller (asusctl Aura / DBus + isolated OpenRGB + PipeWire Audio FX)."""

from __future__ import annotations

import array
import colorsys
import glob
import json
import math
import os
import random
import re
import select
import shlex
import shutil
import subprocess
import threading
import time
from pathlib import Path
from typing import Callable

try:
    import dbus
except ImportError:  # pragma: no cover - optional when running without dbus-python
    dbus = None


_AUDIO_FREQS = (60, 90, 130, 185, 260, 360, 500, 700, 960, 1320, 1800, 2450, 3300, 4400, 5600, 6800)
_AUDIO_RATE = 16000
_AUDIO_WIN = 256
_HANN_256 = tuple(0.5 * (1.0 - math.cos((2.0 * math.pi * i) / (_AUDIO_WIN - 1))) for i in range(_AUDIO_WIN))
_GOERTZEL_COEFFS = tuple(2.0 * math.cos((2.0 * math.pi * f) / _AUDIO_RATE) for f in _AUDIO_FREQS)

_DISABLED_DETECTOR_SUBSTRINGS = (
    "asus aura",
    "rog ally",
    "smbus",
    "motherboard",
    "dram",
    "ddr",
    "geforce",
    "radeon",
    "rtx",
    "gtx",
    "vega",
    "nvidia",
    "amd ",
    "intel ",
    "crucial",
    "kingston",
    "g.skill",
    "asrock",
    "gigabyte",
    "msi mystic",
    "evga",
    "galax",
    "gainward",
    "palit",
    "pny",
    "sapphire",
    "zotac",
    "colorful",
    "powercolor",
    "xfx",
    "ene ",
)

_FALLBACK_DISABLED_DETECTORS = (
    "ASUS Aura Core",
    "ASUS Aura Core Laptop",
    "ASUS Aura Addressable",
    "ASUS Aura Motherboard",
    "ASUS Aura SMBus Motherboard",
    "ASUS Aura USB",
    "ASUS ROG AURA Terminal",
    "ASUS ROG Ally",
)

_THERMAL_STOPS = (
    (45.0, (56, 189, 248)),   # Cyan (#38bdf8)
    (58.0, (52, 211, 153)),   # Emerald (#34d399)
    (70.0, (251, 191, 36)),   # Amber (#fbbf24)
    (82.0, (251, 113, 133)),  # Crimson (#fb7185)
)


class AuraSyncController:
    """Thread-safe, coalescing RGB controller for ASUS Aura (DBus/CLI) and isolated OpenRGB peripherals."""

    ASUS_TOKENS = ("asus", "rog", "tuf", "g513", "g533", "n-key", "ene")
    DIRECTIONS = ("left", "right", "up", "down")
    SOFTWARE_EFFECTS = ("comet", "audio", "stars", "thermal")

    def __init__(self) -> None:
        self._has_asusctl = shutil.which("asusctl") is not None
        self._has_openrgb = shutil.which("openrgb") is not None
        self._has_themer = shutil.which("aphelio-themer") is not None
        self._has_parecord = shutil.which("parecord") is not None

        self._lock = threading.Lock()
        self._openrgb_targets: list[dict] | None = None
        self._openrgb_cfg_dir: str | None = None

        self._asus_dbus_props = None
        self._asus_dbus_path: str | None = None
        self._last_dbus_rgb: tuple[int, int, int] | None = None

        self._fx_stop = threading.Event()
        self._fx_thread: threading.Thread | None = None
        self._fx_active_effect: str = ""
        self._fx_cfg: dict = {}
        self._parecord_proc: subprocess.Popen | None = None
        self._cpu_temp: float = 55.0
        self._audio_cb: Callable[[list[float]], None] | None = None

        # Coalescing worker ("latest wins per task kind") so rapid drags coalesce while zones & aura never clobber
        self._cond = threading.Condition()
        self._pending: dict[str, tuple | None] = {"zones": None, "aura": None}
        self._worker_stop = False
        self._worker = threading.Thread(target=self._worker_loop, daemon=True, name="AuraWorker")
        self._worker.start()

    @staticmethod
    def _clean_hex(color_hex: str) -> str:
        c = re.sub(r"[^0-9a-fA-F]", "", color_hex.lstrip("#"))
        return c.lower() if len(c) == 6 else "38bdf8"

    @staticmethod
    def _hex_to_rgb(hex_lower: str) -> tuple[int, int, int]:
        return (int(hex_lower[0:2], 16), int(hex_lower[2:4], 16), int(hex_lower[4:6], 16))

    @staticmethod
    def _normalize_effect(effect: str) -> str:
        ef = effect.strip().lower()
        aliases = {
            "estático": "static",
            "estatico": "static",
            "direct": "static",
            "pulso": "breathing",
            "breathe": "breathing",
            "onda": "wave",
            "ciclo rgb": "wave",
            "arcoíris": "rainbow",
            "arcoiris": "rainbow",
            "destello": "strobe",
            "pulse": "strobe",
            "cometa": "comet",
            "audio live": "audio",
            "espectro audio": "audio",
            "música": "audio",
            "musica": "audio",
            "música pipewire": "audio",
            "estrellas": "stars",
            "térmico cpu": "thermal",
            "termico cpu": "thermal",
            "termico": "thermal",
        }
        return aliases.get(ef, ef)

    def update_cpu_temp(self, temp: float) -> None:
        with self._lock:
            self._cpu_temp = float(temp)

    def set_audio_callback(self, cb: Callable[[list[float]], None] | None) -> None:
        with self._lock:
            self._audio_cb = cb

    def _emit_audio_levels(self, bands: list[float]) -> None:
        with self._lock:
            cb = self._audio_cb
        if cb is not None:
            try:
                cb(bands)
            except Exception:
                pass

    def _ensure_openrgb_config(self) -> str:
        """Create an isolated OpenRGB config with ASUS Aura/SMBus/GPU/DRAM detectors disabled."""
        with self._lock:
            if self._openrgb_cfg_dir and os.path.isfile(os.path.join(self._openrgb_cfg_dir, "OpenRGB.json")):
                return self._openrgb_cfg_dir

        cfg_dir = Path.home() / ".cache" / "aphelio-control" / "openrgb-cfg"
        cfg_file = cfg_dir / "OpenRGB.json"
        user_cfg = Path.home() / ".config" / "OpenRGB" / "OpenRGB.json"

        try:
            cfg_dir.mkdir(parents=True, exist_ok=True)
            dets: dict[str, bool] = {}
            if user_cfg.is_file():
                try:
                    raw = json.loads(user_cfg.read_text(encoding="utf-8", errors="ignore"))
                    loaded = raw.get("Detectors", {}).get("detectors", {})
                    if isinstance(loaded, dict):
                        for k, v in loaded.items():
                            dets[str(k)] = bool(v)
                except Exception:
                    dets = {}

            for k in list(dets.keys()):
                low = k.lower()
                if any(sub in low for sub in _DISABLED_DETECTOR_SUBSTRINGS) or (
                    self._has_asusctl and low.startswith("asus ")
                ):
                    dets[k] = False

            for k in _FALLBACK_DISABLED_DETECTORS:
                dets[k] = False

            cfg_file.write_text(json.dumps({"Detectors": {"detectors": dets}}, indent=2), encoding="utf-8")
            with self._lock:
                self._openrgb_cfg_dir = str(cfg_dir)
            return str(cfg_dir)
        except Exception:
            return ""

    @staticmethod
    def _parse_openrgb_devices(raw: str, skip_asus: bool) -> list[dict]:
        devices: list[dict] = []
        current: dict | None = None
        seen_hidraws: set[str] = set()

        for line in raw.splitlines():
            m = re.match(r"^\s*(\d+):\s*(.+)$", line)
            if m and not line.startswith("  "):
                if current is not None:
                    devices.append(current)
                current = {
                    "idx": int(m.group(1)),
                    "name": m.group(2).strip(),
                    "location": "",
                    "hidraw": "",
                    "wireless_idx": "",
                    "modes": [],
                }
                continue
            if current is None:
                continue
            s = line.strip()
            if s.startswith("Location:"):
                loc = s.split(":", 1)[1].strip()
                current["location"] = loc
                hm = re.search(r"(/dev/hidraw\d+)", loc)
                if hm:
                    current["hidraw"] = hm.group(1)
            elif s.startswith("Wireless Index:"):
                current["wireless_idx"] = s.split(":", 1)[1].strip()
            elif s.startswith("Modes:"):
                modes_raw = s.split(":", 1)[1].strip().replace("[", "").replace("]", "")
                try:
                    current["modes"] = shlex.split(modes_raw)
                except ValueError:
                    current["modes"] = [tok.strip("'\"") for tok in modes_raw.split()]

        if current is not None:
            devices.append(current)

        filtered: list[dict] = []
        for d in devices:
            low = d["name"].lower()
            if skip_asus and any(tok in low for tok in AuraSyncController.ASUS_TOKENS):
                continue
            if d["wireless_idx"] == "255":
                continue
            hr = d["hidraw"]
            if hr and hr in seen_hidraws:
                continue
            if hr:
                seen_hidraws.add(hr)
            filtered.append(d)
        return filtered

    def warmup(self) -> list[dict]:
        """Discover non-ASUS OpenRGB targets once on a background thread using isolated config."""
        with self._lock:
            if self._openrgb_targets is not None:
                return list(self._openrgb_targets)

        targets: list[dict] = []
        if self._has_openrgb:
            cfg_dir = self._ensure_openrgb_config()
            cmd = ["openrgb"]
            if cfg_dir:
                cmd.extend(["--config", cfg_dir])
            cmd.extend(["--noautoconnect", "-ld"])
            try:
                out = subprocess.check_output(
                    cmd,
                    text=True,
                    stdin=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    timeout=5.0,
                )
                targets = self._parse_openrgb_devices(out, skip_asus=self._has_asusctl)
            except Exception:
                targets = []

        with self._lock:
            if self._openrgb_targets is None:
                self._openrgb_targets = targets
        return list(targets)

    def _run_sync(self, cmd: list[str], timeout: float = 4.0) -> bool:
        try:
            res = subprocess.run(
                cmd,
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=timeout,
                check=False,
            )
            return res.returncode == 0
        except Exception:
            return False

    def _get_asus_dbus_props(self):
        """Return (Properties interface, aura object path) on xyz.ljones.Asusd, cached."""
        if dbus is None or not self._has_asusctl:
            return None
        with self._lock:
            if self._asus_dbus_props is not None:
                return self._asus_dbus_props

        try:
            bus = dbus.SystemBus()
            root_obj = bus.get_object("xyz.ljones.Asusd", "/xyz/ljones/aura")
            xml = dbus.Interface(root_obj, "org.freedesktop.DBus.Introspectable").Introspect()
            children = re.findall(r'<node\s+name="([^"]+)"', xml)
            if not children:
                return None
            aura_path = f"/xyz/ljones/aura/{children[0]}"
            aura_obj = bus.get_object("xyz.ljones.Asusd", aura_path)
            props = dbus.Interface(aura_obj, "org.freedesktop.DBus.Properties")
            with self._lock:
                self._asus_dbus_props = props
                self._asus_dbus_path = aura_path
            return props
        except Exception:
            return None

    def _set_asus_dbus_brightness(self, brightness_pct: int) -> bool:
        props = self._get_asus_dbus_props()
        if props is None or dbus is None:
            return False
        if brightness_pct <= 0:
            lvl = 0
        elif brightness_pct <= 33:
            lvl = 1
        elif brightness_pct <= 66:
            lvl = 2
        else:
            lvl = 3
        try:
            props.Set("xyz.ljones.Aura", "Brightness", dbus.UInt32(lvl, variant_level=1))
            return True
        except Exception:
            with self._lock:
                self._asus_dbus_props = None
            return False

    def _set_asus_dbus_static(self, r: int, g: int, b: int, force: bool = False) -> bool:
        props = self._get_asus_dbus_props()
        if props is None or dbus is None:
            return False
        rc = max(0, min(255, int(r)))
        gc = max(0, min(255, int(g)))
        bc = max(0, min(255, int(b)))

        with self._lock:
            last = self._last_dbus_rgb
        if not force and last is not None:
            if abs(rc - last[0]) + abs(gc - last[1]) + abs(bc - last[2]) < 5:
                return True

        try:
            payload = dbus.Struct(
                (
                    dbus.UInt32(0),
                    dbus.UInt32(0),
                    dbus.Struct((dbus.Byte(rc), dbus.Byte(gc), dbus.Byte(bc)), signature="yyy"),
                    dbus.Struct((dbus.Byte(0), dbus.Byte(0), dbus.Byte(0)), signature="yyy"),
                    dbus.String("Med"),
                    dbus.String("Right"),
                ),
                signature="uu(yyy)(yyy)ss",
                variant_level=1,
            )
            props.Set("xyz.ljones.Aura", "LedModeData", payload)
            with self._lock:
                self._last_dbus_rgb = (rc, gc, bc)
            return True
        except Exception:
            with self._lock:
                self._asus_dbus_props = None
            return False

    def _apply_asusctl_sync(self, hex_lower: str, effect: str, speed: int, brightness: int, direction: str) -> bool:
        if not self._has_asusctl:
            return False
        spd = "low" if speed < 35 else ("high" if speed >= 75 else "med")
        dir_val = direction if direction in self.DIRECTIONS else "right"
        if brightness <= 0:
            lvl = "off"
        elif brightness <= 33:
            lvl = "low"
        elif brightness <= 66:
            lvl = "med"
        else:
            lvl = "high"

        ok = self._set_asus_dbus_brightness(brightness)
        if not ok:
            ok = self._run_sync(["asusctl", "leds", "set", lvl], timeout=2.5)
        if brightness <= 0:
            return ok

        ef = self._normalize_effect(effect)
        if ef == "static":
            r, g, b = self._hex_to_rgb(hex_lower)
            if self._set_asus_dbus_static(r, g, b, force=True):
                return True
            cmd = ["asusctl", "aura", "effect", "static", "-c", hex_lower]
        elif ef == "breathing":
            cmd = ["asusctl", "aura", "effect", "breathe", "--colour", hex_lower, "--colour2", "090c14", "--speed", spd]
        elif ef == "wave":
            cmd = ["asusctl", "aura", "effect", "rainbow-cycle", "--speed", spd]
        elif ef == "rainbow":
            cmd = ["asusctl", "aura", "effect", "rainbow-wave", "--direction", dir_val, "--speed", spd]
        elif ef == "strobe":
            cmd = ["asusctl", "aura", "effect", "pulse", "-c", hex_lower]
        else:
            cmd = ["asusctl", "aura", "effect", "static", "-c", hex_lower]

        return self._run_sync(cmd, timeout=2.5) or ok

    @staticmethod
    def _pick_openrgb_mode(effect: str, brightness: int, supported_modes: list[str]) -> str:
        if brightness <= 0:
            desired = ["Off"]
        else:
            ef = effect.lower()
            if ef in ("breathing", "pulso", "strobe", "destello", "pulse", "comet", "stars", "audio"):
                desired = ["Breathing", "Static"]
            elif ef in ("wave", "onda", "rainbow", "arcoíris"):
                desired = ["Spectrum Cycle", "Rainbow Wave", "Cycle", "Static"]
            else:
                desired = ["Static", "Direct"]

        for cand in desired:
            for sup in supported_modes:
                if sup.lower() == cand.lower():
                    return sup
        return desired[0]

    def _apply_openrgb_sync(self, hex_upper: str, effect: str, brightness: int, speed: int = 68) -> bool:
        if not self._has_openrgb:
            return False
        targets = self.warmup()
        if not targets:
            return False

        cfg_dir = self._ensure_openrgb_config()
        cmd = ["openrgb"]
        if cfg_dir:
            cmd.extend(["--config", cfg_dir])
        cmd.append("--noautoconnect")

        b_clamped = str(max(0, min(100, int(brightness))))
        s_clamped = str(max(0, min(100, int(speed))))
        for dev in targets:
            mode = self._pick_openrgb_mode(effect, brightness, dev.get("modes", []))
            cmd.extend(["-d", str(dev["idx"]), "-m", mode, "-c", hex_upper, "-b", b_clamped])
            if mode.lower() != "static" and brightness > 0:
                cmd.extend(["-s", s_clamped])
        return self._run_sync(cmd, timeout=5.0)

    def _apply_sysfs_fallback(self, brightness: int) -> None:
        for led_dir in glob.glob("/sys/class/leds/*kbd*"):
            bfile = os.path.join(led_dir, "brightness")
            mfile = os.path.join(led_dir, "max_brightness")
            try:
                if os.access(bfile, os.W_OK):
                    max_b = int(open(mfile, encoding="utf-8").read().strip()) if os.path.exists(mfile) else 3
                    target = max(0, min(max_b, int(round(brightness / 100.0 * max_b))))
                    with open(bfile, "w", encoding="utf-8") as f:
                        f.write(str(target))
            except Exception:
                pass

    @staticmethod
    def _thermal_rgb_and_bucket(temp: float, prev_bucket: int | None = None) -> tuple[tuple[int, int, int], int]:
        # Smooth RGB interpolation across thermal stops
        if temp <= _THERMAL_STOPS[0][0]:
            rgb = _THERMAL_STOPS[0][1]
        elif temp >= _THERMAL_STOPS[-1][0]:
            rgb = _THERMAL_STOPS[-1][1]
        else:
            rgb = _THERMAL_STOPS[-1][1]
            for i in range(len(_THERMAL_STOPS) - 1):
                t0, c0 = _THERMAL_STOPS[i]
                t1, c1 = _THERMAL_STOPS[i + 1]
                if t0 <= temp <= t1:
                    f = (temp - t0) / max(0.1, t1 - t0)
                    rgb = (
                        int(round(c0[0] + (c1[0] - c0[0]) * f)),
                        int(round(c0[1] + (c1[1] - c0[1]) * f)),
                        int(round(c0[2] + (c1[2] - c0[2]) * f)),
                    )
                    break

        # 4 discrete buckets for mouse updates with 2C hysteresis
        thresholds = (50.0, 63.0, 75.0)
        if prev_bucket is None:
            bucket = 0 if temp < 50 else (1 if temp < 63 else (2 if temp < 75 else 3))
        else:
            bucket = prev_bucket
            while bucket < 3 and temp >= thresholds[bucket] + 1.5:
                bucket += 1
            while bucket > 0 and temp <= thresholds[bucket - 1] - 1.5:
                bucket -= 1
        return rgb, bucket

    def _stop_fx_thread(self) -> None:
        self._fx_stop.set()
        proc = self._parecord_proc
        if proc is not None and proc.poll() is None:
            try:
                proc.terminate()
            except Exception:
                pass
        th = self._fx_thread
        if th is not None and th.is_alive() and threading.current_thread() is not th:
            th.join(timeout=1.2)
        if proc is not None and proc.poll() is None:
            try:
                proc.kill()
                proc.wait(timeout=0.4)
            except Exception:
                pass
        self._parecord_proc = None
        self._fx_thread = None
        self._fx_active_effect = ""
        with self._lock:
            self._last_dbus_rgb = None
        self._emit_audio_levels([0.0] * len(_AUDIO_FREQS))

    def _get_fx_cfg(self) -> dict:
        with self._lock:
            return dict(self._fx_cfg)

    def _start_parecord(self) -> subprocess.Popen | None:
        if not self._has_parecord:
            return None
        candidates = ["@DEFAULT_MONITOR@"]
        try:
            sink = subprocess.check_output(
                ["pactl", "get-default-sink"], text=True, stderr=subprocess.DEVNULL, timeout=1.0
            ).strip()
            if sink:
                candidates.append(f"{sink}.monitor")
        except Exception:
            pass

        for dev in candidates:
            if self._fx_stop.is_set():
                return None
            try:
                proc = subprocess.Popen(
                    [
                        "parecord",
                        "--raw",
                        "--format=s16le",
                        "--channels=1",
                        f"--rate={_AUDIO_RATE}",
                        "--latency-msec=40",
                        f"--device={dev}",
                    ],
                    stdin=subprocess.DEVNULL,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.DEVNULL,
                )
                if proc.stdout is None:
                    proc.terminate()
                    continue
                ready, _, _ = select.select([proc.stdout], [], [], 0.8)
                if ready and proc.poll() is None:
                    return proc
                proc.terminate()
                try:
                    proc.wait(timeout=0.3)
                except Exception:
                    proc.kill()
            except Exception:
                pass
        return None

    @staticmethod
    def _compute_audio_bands(pcm_bytes: bytes, agc_peak: float) -> tuple[list[float], float]:
        samples = array.array("h")
        samples.frombytes(pcm_bytes)
        if len(samples) < _AUDIO_WIN:
            return [0.0] * len(_AUDIO_FREQS), agc_peak

        seg = samples[-_AUDIO_WIN:]
        windowed = [(seg[i] / 32768.0) * _HANN_256[i] for i in range(_AUDIO_WIN)]
        mags = []
        for coeff in _GOERTZEL_COEFFS:
            s_prev = 0.0
            s_prev2 = 0.0
            for x in windowed:
                s = x + coeff * s_prev - s_prev2
                s_prev2 = s_prev
                s_prev = s
            power = s_prev2 * s_prev2 + s_prev * s_prev - coeff * s_prev * s_prev2
            mags.append(math.sqrt(max(0.0, power)) / (_AUDIO_WIN * 0.5))

        frame_peak = max(mags) if mags else 0.0
        # Silence gate prevents magnifying tiny D/A noise floor
        if frame_peak < 0.0018:
            return [0.0] * len(_AUDIO_FREQS), max(0.015, agc_peak * 0.96)

        new_peak = max(frame_peak, agc_peak * 0.965, 0.015)
        bands = [min(1.0, math.pow(m / new_peak, 0.72)) for m in mags]
        return bands, new_peak

    def _run_audio_loop(self) -> None:
        proc = self._start_parecord()
        self._parecord_proc = proc
        agc_peak = 0.04
        smooth_bands = [0.0] * len(_AUDIO_FREQS)
        last_hw_push = 0.0
        last_ui_push = 0.0

        try:
            while not self._fx_stop.is_set():
                cfg = self._get_fx_cfg()
                base_r, base_g, base_b = self._hex_to_rgb(cfg.get("hex", "38bdf8"))
                h, s, _ = colorsys.rgb_to_hsv(base_r / 255.0, base_g / 255.0, base_b / 255.0)
                bright_scale = max(0.15, min(1.0, cfg.get("brightness", 100) / 100.0))
                target = cfg.get("target", "all")

                if proc is not None and proc.stdout is not None and proc.poll() is None:
                    ready, _, _ = select.select([proc.stdout], [], [], 0.25)
                    if self._fx_stop.is_set():
                        break
                    if ready:
                        chunk = proc.stdout.read(2048)
                        if not chunk:
                            proc = None
                            continue
                        raw_bands, agc_peak = self._compute_audio_bands(chunk, agc_peak)
                        for i, val in enumerate(raw_bands):
                            coef = 0.62 if val > smooth_bands[i] else 0.28
                            smooth_bands[i] += (val - smooth_bands[i]) * coef
                    else:
                        smooth_bands = [b * 0.85 for b in smooth_bands]
                else:
                    # Graceful rhythmic fallback only if PipeWire capture tool unavailable
                    t = time.monotonic()
                    smooth_bands = [0.15 + 0.1 * abs(math.sin(t * 2.5 + i * 0.3)) for i in range(len(_AUDIO_FREQS))]
                    time.sleep(0.08)

                now = time.monotonic()
                if now - last_ui_push >= 0.055:
                    self._emit_audio_levels(list(smooth_bands))
                    last_ui_push = now

                if target in ("all", "asus") and now - last_hw_push >= 0.08:
                    bass = sum(smooth_bands[0:4]) / 4.0
                    mid = sum(smooth_bands[4:10]) / 6.0
                    treble = sum(smooth_bands[10:16]) / 6.0
                    energy = min(1.0, bass * 0.58 + mid * 0.28 + treble * 0.14)
                    # Gentle ambient floor (0.14) + punchy beat response + slight hue shimmer on treble
                    lum = min(1.0, (0.14 + 0.86 * math.pow(energy, 0.82))) * bright_scale
                    hue_shift = (h + treble * 0.12 - mid * 0.03) % 1.0
                    rf, gf, bf = colorsys.hsv_to_rgb(hue_shift, min(1.0, max(0.35, s)), lum)
                    self._set_asus_dbus_static(int(rf * 255), int(gf * 255), int(bf * 255))
                    last_hw_push = now
        finally:
            if proc is not None and proc.poll() is None:
                try:
                    proc.terminate()
                    proc.wait(timeout=0.4)
                except Exception:
                    try:
                        proc.kill()
                    except Exception:
                        pass
            self._parecord_proc = None

    def _fx_loop(self, initial_effect: str) -> None:
        if initial_effect == "audio":
            self._run_audio_loop()
            return

        t0 = time.monotonic()
        twinkle_val = 0.0
        next_twinkle = 0.0
        prev_bucket: int | None = None

        while not self._fx_stop.is_set():
            cfg = self._get_fx_cfg()
            ef = cfg.get("effect", initial_effect)
            base_r, base_g, base_b = self._hex_to_rgb(cfg.get("hex", "38bdf8"))
            speed = max(10, min(100, int(cfg.get("speed", 68))))
            bright_scale = max(0.15, min(1.0, int(cfg.get("brightness", 100)) / 100.0))
            target = cfg.get("target", "all")
            direction = cfg.get("direction", "right")
            now = time.monotonic()
            dt = now - t0

            if ef == "comet":
                freq = 0.45 + (speed / 100.0) * 1.15
                phase = (dt * freq) % 1.0
                if direction == "left":
                    phase = 1.0 - phase
                if phase < 0.15:
                    # Bright white-tinted comet head
                    tail = phase / 0.15
                    lvl = (0.65 + 0.35 * tail) * bright_scale
                    r = int((base_r + (255 - base_r) * 0.48 * tail) * lvl)
                    g = int((base_g + (255 - base_g) * 0.48 * tail) * lvl)
                    b = int((base_b + (255 - base_b) * 0.48 * tail) * lvl)
                else:
                    lvl = (0.12 + 0.88 * math.exp(-4.6 * (phase - 0.15))) * bright_scale
                    r = int(base_r * lvl)
                    g = int(base_g * lvl)
                    b = int(base_b * lvl)
                if target in ("all", "asus"):
                    self._set_asus_dbus_static(r, g, b)
                self._fx_stop.wait(0.08)

            elif ef == "stars":
                if now >= next_twinkle:
                    twinkle_val = random.uniform(0.72, 1.0)
                    interval = max(0.18, 0.85 - (speed / 100.0) * 0.62)
                    next_twinkle = now + random.uniform(interval * 0.5, interval * 1.4)
                else:
                    twinkle_val *= 0.82
                lvl = min(1.0, 0.15 + 0.85 * twinkle_val) * bright_scale
                glint = max(0.0, twinkle_val - 0.55) * 0.7
                r = int(min(255, base_r * lvl + 255 * glint * bright_scale))
                g = int(min(255, base_g * lvl + 255 * glint * bright_scale))
                b = int(min(255, base_b * lvl + 255 * glint * bright_scale))
                if target in ("all", "asus"):
                    self._set_asus_dbus_static(r, g, b)
                self._fx_stop.wait(0.085)

            elif ef == "thermal":
                with self._lock:
                    temp = self._cpu_temp
                (tr, tg, tb), new_bucket = self._thermal_rgb_and_bucket(temp, prev_bucket)
                r = int(tr * bright_scale)
                g = int(tg * bright_scale)
                b = int(tb * bright_scale)
                if target in ("all", "asus"):
                    self._set_asus_dbus_static(r, g, b)
                if target in ("all", "openrgb") and new_bucket != prev_bucket:
                    prev_bucket = new_bucket
                    th_hex = f"{tr:02X}{tg:02X}{tb:02X}"
                    self._apply_openrgb_sync(th_hex, "static", int(bright_scale * 100), speed)
                self._fx_stop.wait(0.5)
            else:
                break

    def _worker_loop(self) -> None:
        while True:
            with self._cond:
                while self._pending["zones"] is None and self._pending["aura"] is None and not self._worker_stop:
                    self._cond.wait()
                if self._worker_stop:
                    return
                zones_task = self._pending["zones"]
                aura_task = self._pending["aura"]
                self._pending["zones"] = None
                self._pending["aura"] = None

            if zones_task is not None:
                _, keyboard_on, lightbar_on = zones_task
                if self._has_asusctl:
                    k_cmd = ["asusctl", "aura", "power", "keyboard", "--boot"]
                    if keyboard_on:
                        k_cmd.append("--awake")
                    l_cmd = ["asusctl", "aura", "power", "lightbar", "--boot"]
                    if lightbar_on:
                        l_cmd.append("--awake")
                    self._run_sync(k_cmd, timeout=2.5)
                    self._run_sync(l_cmd, timeout=2.5)

            if aura_task is not None:
                _, hex_lower, effect, speed, brightness, target, direction = aura_task
                ef = self._normalize_effect(effect)

                if brightness <= 0 or ef not in self.SOFTWARE_EFFECTS:
                    self._stop_fx_thread()
                    if target in ("all", "asus"):
                        self._apply_asusctl_sync(hex_lower, ef, speed, brightness, direction)
                        if not self._has_asusctl:
                            self._apply_sysfs_fallback(brightness)
                    if target in ("all", "openrgb"):
                        self._apply_openrgb_sync(hex_lower.upper(), ef, brightness, speed)
                else:
                    need_restart = (
                        self._fx_thread is None
                        or not self._fx_thread.is_alive()
                        or self._fx_active_effect != ef
                    )
                    if need_restart:
                        self._stop_fx_thread()

                    with self._lock:
                        self._fx_cfg = {
                            "hex": hex_lower,
                            "effect": ef,
                            "speed": speed,
                            "brightness": brightness,
                            "target": target,
                            "direction": direction,
                        }
                        cpu_t = self._cpu_temp

                    if target in ("all", "asus"):
                        if not self._set_asus_dbus_brightness(brightness) and self._has_asusctl:
                            lvl = "low" if brightness <= 33 else ("med" if brightness <= 66 else "high")
                            self._run_sync(["asusctl", "leds", "set", lvl], timeout=2.0)

                    if need_restart:
                        self._fx_stop.clear()
                        self._fx_active_effect = ef
                        self._fx_thread = threading.Thread(
                            target=self._fx_loop, args=(ef,), daemon=True, name=f"AuraFX-{ef}"
                        )
                        self._fx_thread.start()

                    if target in ("all", "openrgb"):
                        if ef == "thermal":
                            (tr, tg, tb), _ = self._thermal_rgb_and_bucket(cpu_t)
                            self._apply_openrgb_sync(f"{tr:02X}{tg:02X}{tb:02X}", "static", brightness, speed)
                        else:
                            self._apply_openrgb_sync(hex_lower.upper(), ef, brightness, speed)

    def apply_aura(
        self,
        color_hex: str,
        effect: str,
        speed: int,
        brightness: int,
        target: str = "all",
        direction: str = "right",
    ) -> str:
        if target == "none":
            return "Ningún dispositivo RGB seleccionado"
        hex_lower = self._clean_hex(color_hex)
        ef = self._normalize_effect(effect)
        with self._cond:
            self._pending["aura"] = ("aura", hex_lower, ef, int(speed), int(brightness), target, direction)
            self._cond.notify()

        if brightness <= 0:
            return "LEDs apagados (brillo 0%)"
        tgt_lbl = {"all": "Teclado/Base + Mouse", "asus": "Portátil ASUS Aura", "openrgb": "Ratón OpenRGB"}.get(target, target)
        ef_lbl = {
            "static": "Estático",
            "breathing": "Pulso",
            "wave": "Ciclo RGB",
            "rainbow": "Arcoíris",
            "strobe": "Destello",
            "comet": "Cometa",
            "audio": "Audio Live",
            "stars": "Estrellas",
            "thermal": "Térmico CPU",
        }.get(ef, effect)
        return f"Aura aplicado en {tgt_lbl} ({ef_lbl} · #{hex_lower})"

    def set_asus_zone_power(self, keyboard_on: bool, lightbar_on: bool) -> str:
        with self._cond:
            self._pending["zones"] = ("zones", bool(keyboard_on), bool(lightbar_on))
            self._cond.notify()
        return f"Zonas ASUS: Teclado {'ON' if keyboard_on else 'OFF'} · Barra Base {'ON' if lightbar_on else 'OFF'}"

    def sync_shell_accent(self, color_hex: str) -> str:
        if self._has_themer:
            try:
                subprocess.Popen(
                    ["aphelio-themer", "--accent", color_hex],
                    stdin=subprocess.DEVNULL,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
                return f"Acento {color_hex} sincronizado con Aphelio Shell"
            except Exception:
                pass
        return f"Acento {color_hex} guardado para Aphelio Shell"

    def shutdown(self) -> None:
        self._stop_fx_thread()
        with self._cond:
            self._worker_stop = True
            self._cond.notify_all()
        if self._worker.is_alive():
            self._worker.join(timeout=1.5)

"""Aura Sync RGB controller (OpenRGB CLI/SDK + /sys/class/leds + aphelio-themer)."""

from __future__ import annotations

import glob
import os
import shutil
import subprocess


class AuraSyncController:
    """Applies RGB colors/effects to OpenRGB, sysfs keyboard LEDs, and Aphelio Shell."""

    EFFECT_MAP = {
        "Estático": "Static",
        "static": "Static",
        "Pulso": "Breathing",
        "breathing": "Breathing",
        "Onda": "Spectrum Cycle",
        "wave": "Spectrum Cycle",
        "Arcoíris": "Rainbow Wave",
        "rainbow": "Rainbow Wave",
        "Destello": "Flashing",
        "strobe": "Flashing",
        "Música PipeWire": "Direct",
        "audio": "Direct",
    }

    def __init__(self) -> None:
        self._has_openrgb = shutil.which("openrgb") is not None
        self._has_themer = shutil.which("aphelio-themer") is not None

    @staticmethod
    def _hex_to_rgb(color_hex: str) -> tuple[int, int, int]:
        c = color_hex.lstrip("#")
        if len(c) != 6:
            return (56, 189, 248)
        return int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)

    def apply_aura(self, color_hex: str, effect: str, speed: int, brightness: int) -> str:
        r, g, b = self._hex_to_rgb(color_hex)
        rgb_str = f"{r:02X}{g:02X}{b:02X}"
        applied: list[str] = []

        # 1. OpenRGB CLI
        if self._has_openrgb:
            mode = self.EFFECT_MAP.get(effect, "Static")
            try:
                subprocess.Popen(
                    ["openrgb", "--color", rgb_str, "--mode", mode, "--brightness", str(max(0, min(100, brightness)))],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
                applied.append("OpenRGB")
            except Exception:
                pass

        # 2. sysfs keyboard/chassis LEDs
        for led_dir in glob.glob("/sys/class/leds/*kbd*"):
            bfile = os.path.join(led_dir, "brightness")
            mfile = os.path.join(led_dir, "max_brightness")
            try:
                if os.access(bfile, os.W_OK):
                    max_b = int(open(mfile).read().strip()) if os.path.exists(mfile) else 3
                    target = max(0, min(max_b, int(round(brightness / 100.0 * max_b))))
                    with open(bfile, "w", encoding="utf-8") as f:
                        f.write(str(target))
                    applied.append("sysfs-leds")
            except Exception:
                pass

        if not applied:
            return f"Vista previa Aura Sync ({effect} · {color_hex})"
        return f"Aura aplicado en {', '.join(applied)} ({effect} · {color_hex})"

    def sync_shell_accent(self, color_hex: str) -> str:
        if self._has_themer:
            try:
                subprocess.Popen(
                    ["aphelio-themer", "--accent", color_hex],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
                return f"Acento {color_hex} sincronizado con Aphelio Shell"
            except Exception:
                pass
        return f"Acento {color_hex} guardado para Aphelio Shell"

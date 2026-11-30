#!/usr/bin/env python3
"""Aphelio Connect Bridge — Daemon HTTP/WebSocket ligero para Wayland (puerto 8765)."""

from __future__ import annotations

import asyncio
import base64
import hashlib
import hmac
import json
import mimetypes
import os
import random
import re
import secrets
import shutil
import socket
import struct
import subprocess
import time
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, unquote, urlparse

HOST = "0.0.0.0"
PORT = int(os.environ.get("APHELIO_CONNECT_PORT", "8765"))
DOWNLOAD_DIR = Path.home() / "Descargas" / "AphelioConnect"
STATE_DIR = Path.home() / ".local" / "share" / "aphelio-connect"
HISTORY_FILE = STATE_DIR / "transfers.json"
TOKEN_SECRET = secrets.token_bytes(32)
WS_GUID = "258EAFA5-E914-47DA-95CE-C5AB0DC85B11"


def get_local_ip() -> str:
    """Detecta automáticamente la IP de la red activa, priorizando Wi-Fi (wl*) para el celular."""
    rc, out = run_cmd(["ip", "-4", "-o", "addr", "show", "up"], timeout=1.5)
    wifi_ip = ""
    lan_ip = ""
    if rc == 0:
        for line in out.decode("utf-8", errors="ignore").splitlines():
            if any(skip in line for skip in (" lo ", " virbr", " docker", " veth", " br-")):
                continue
            m = re.search(r"^\d+:\s+(\S+)\s+inet\s+([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)/", line)
            if not m:
                continue
            iface, ip = m.group(1), m.group(2)
            if ip.startswith("127."):
                continue
            if iface.startswith("wl") and not wifi_ip:
                wifi_ip = ip
            elif not lan_ip:
                lan_ip = ip
    if wifi_ip:
        return wifi_ip
    if lan_ip:
        return lan_ip
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.connect(("8.8.8.8", 80))
        return sock.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        sock.close()


def get_all_local_ips() -> list[str]:
    """Lista todas las IPv4 activas de red física (Wi-Fi / Ethernet)."""
    rc, out = run_cmd(["ip", "-4", "-o", "addr", "show", "up"], timeout=1.5)
    ips: list[str] = []
    if rc == 0:
        for line in out.decode("utf-8", errors="ignore").splitlines():
            if any(skip in line for skip in (" lo ", " virbr", " docker", " veth", " br-")):
                continue
            m = re.search(r"\binet\s+([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)/", line)
            if m:
                ip = m.group(1)
                if not ip.startswith("127.") and ip not in ips:
                    ips.append(ip)
    if not ips:
        ips.append(get_local_ip())
    return ips


def run_cmd(cmd: list[str], input_bytes: bytes | None = None, timeout: float = 4.0) -> tuple[int, bytes]:
    """Ejecuta un comando del sistema de forma segura."""
    try:
        res = subprocess.run(
            cmd,
            input=input_bytes,
            capture_output=True,
            timeout=timeout,
            check=False,
        )
        return res.returncode, res.stdout
    except (OSError, subprocess.SubprocessError):
        return 1, b""


def make_token(device_name: str) -> str:
    """Genera un token HMAC-SHA256 local compacto tipo JWT."""
    header = base64.urlsafe_b64encode(b'{"alg":"HS256","typ":"JWT"}').rstrip(b"=").decode()
    payload_raw = json.dumps({"sub": device_name, "iat": int(time.time())}).encode()
    payload = base64.urlsafe_b64encode(payload_raw).rstrip(b"=").decode()
    sig = hmac.new(TOKEN_SECRET, f"{header}.{payload}".encode(), hashlib.sha256).digest()
    sig_b64 = base64.urlsafe_b64encode(sig).rstrip(b"=").decode()
    return f"{header}.{payload}.{sig_b64}"


def verify_token(token: str) -> bool:
    """Valida un token emitido por este demonio o acepta en modo PIN emparejado."""
    parts = token.split(".")
    if len(parts) != 3:
        return False
    expected = hmac.new(TOKEN_SECRET, f"{parts[0]}.{parts[1]}".encode(), hashlib.sha256).digest()
    expected_b64 = base64.urlsafe_b64encode(expected).rstrip(b"=").decode()
    return hmac.compare_digest(parts[2], expected_b64)


class BridgeState:
    """Estado compartido del servidor puente."""

    def __init__(self) -> None:
        DOWNLOAD_DIR.mkdir(parents=True, exist_ok=True)
        STATE_DIR.mkdir(parents=True, exist_ok=True)
        self.pin: str = f"{random.randint(1000, 9999)}"
        self.hostname: str = socket.gethostname()
        self.ip: str = get_local_ip()
        self.preferred_ip: str = ""
        self.connected_device: str = ""
        self.paired_tokens: set[str] = set()
        self.ws_clients: set[asyncio.StreamWriter] = set()
        self.transfers: list[dict[str, Any]] = self._load_transfers()
        self.messages: list[dict[str, Any]] = []
        self.avahi_proc: subprocess.Popen[bytes] | None = None
        self.tunnel_proc: subprocess.Popen[bytes] | None = None
        self.tunnel_url: str = ""
        self.screen_w: int = 1920
        self.screen_h: int = 1080
        self.drag_active: bool = False

    def _load_transfers(self) -> list[dict[str, Any]]:
        if HISTORY_FILE.exists():
            try:
                data = json.loads(HISTORY_FILE.read_text(encoding="utf-8"))
                if isinstance(data, list):
                    return data[:100]
            except (OSError, json.JSONDecodeError):
                pass
        return []

    def record_transfer(self, name: str, size: int, sha256: str, direction: str) -> None:
        item = {
            "name": name,
            "size": size,
            "sha256": sha256,
            "direction": direction,
            "timestamp": int(time.time()),
            "path": str(DOWNLOAD_DIR / name),
        }
        self.transfers.insert(0, item)
        self.transfers = self.transfers[:100]
        try:
            HISTORY_FILE.write_text(json.dumps(self.transfers, indent=2), encoding="utf-8")
        except OSError:
            pass

    def start_mdns(self) -> None:
        if shutil.which("avahi-publish-service") and self.avahi_proc is None:
            try:
                self.avahi_proc = subprocess.Popen(
                    [
                        "avahi-publish-service",
                        f"AphelioConnect-{self.hostname}",
                        "_aphelioconnect._tcp",
                        str(PORT),
                        f"host={self.hostname}",
                    ],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
            except OSError:
                self.avahi_proc = None

    def stop_mdns(self) -> None:
        if self.avahi_proc and self.avahi_proc.poll() is None:
            self.avahi_proc.terminate()
            self.avahi_proc = None

    def start_tunnel(self) -> str:
        if self.tunnel_url and self.tunnel_proc and self.tunnel_proc.poll() is None:
            return self.tunnel_url
        cf = shutil.which("cloudflared") or str(Path.home() / ".local" / "bin" / "cloudflared")
        if not Path(cf).is_file():
            return ""
        self.stop_tunnel()
        self.tunnel_proc = subprocess.Popen(
            [cf, "tunnel", "--url", f"http://127.0.0.1:{PORT}"],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        deadline = time.time() + 10.0
        while time.time() < deadline and self.tunnel_proc.stdout:
            line = self.tunnel_proc.stdout.readline().decode("utf-8", errors="ignore")
            if not line:
                break
            m = re.search(r"https://[a-zA-Z0-9-]+\.trycloudflare\.com", line)
            if m:
                self.tunnel_url = m.group(0)
                return self.tunnel_url
        return ""

    def stop_tunnel(self) -> None:
        if self.tunnel_proc and self.tunnel_proc.poll() is None:
            self.tunnel_proc.terminate()
        self.tunnel_proc = None
        self.tunnel_url = ""


STATE = BridgeState()


def get_system_telemetry() -> dict[str, Any]:
    """Lee RAM, CPU, volumen, brillo y pista multimedia en tiempo real."""
    all_ips = get_all_local_ips()
    if STATE.preferred_ip and STATE.preferred_ip in all_ips:
        STATE.ip = STATE.preferred_ip
    else:
        STATE.ip = get_local_ip()
    ram_used_gb = 0.0
    ram_total_gb = 0.0
    try:
        meminfo = Path("/proc/meminfo").read_text(encoding="utf-8")
        vals: dict[str, int] = {}
        for line in meminfo.splitlines():
            parts = line.split()
            if len(parts) >= 2 and parts[1].isdigit():
                vals[parts[0].rstrip(":")] = int(parts[1])
        total_kb = vals.get("MemTotal", 0)
        avail_kb = vals.get("MemAvailable", 0)
        ram_total_gb = round(total_kb / 1048576.0, 1)
        ram_used_gb = round((total_kb - avail_kb) / 1048576.0, 1)
    except OSError:
        pass

    vol_pct = 50
    rc, out = run_cmd(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
    if rc == 0:
        m = re.search(r"([0-9]+\.[0-9]+)", out.decode(errors="ignore"))
        if m:
            vol_pct = max(0, min(150, int(round(float(m.group(1)) * 100))))

    bright_pct = 80
    if shutil.which("brightnessctl"):
        rc_b, out_b = run_cmd(["brightnessctl", "-m"])
        if rc_b == 0:
            cols = out_b.decode(errors="ignore").strip().split(",")
            if len(cols) >= 4 and cols[3].endswith("%"):
                try:
                    bright_pct = int(cols[3].rstrip("%"))
                except ValueError:
                    pass

    media_title = "Sin reproducción"
    media_artist = "AphelioOS"
    media_status = "Stopped"
    if shutil.which("playerctl"):
        rc_m, out_m = run_cmd(["playerctl", "metadata", "--format", "{{status}}||{{title}}||{{artist}}"])
        if rc_m == 0:
            parts = out_m.decode(errors="ignore").strip().split("||")
            if len(parts) == 3:
                media_status = parts[0] or "Stopped"
                media_title = parts[1] or "Sin reproducción"
                media_artist = parts[2] or "AphelioOS"

    base_url = STATE.tunnel_url if STATE.tunnel_url else f"http://{STATE.ip}:{PORT}"
    return {
        "hostname": STATE.hostname,
        "ip": STATE.ip,
        "available_ips": all_ips,
        "port": PORT,
        "pin": STATE.pin,
        "tunnel_url": STATE.tunnel_url,
        "base_url": base_url,
        "connected_device": STATE.connected_device,
        "ram_used_gb": ram_used_gb,
        "ram_total_gb": ram_total_gb,
        "volume": vol_pct,
        "brightness": bright_pct,
        "media_status": media_status,
        "media_title": media_title,
        "media_artist": media_artist,
        "ws_clients": len(STATE.ws_clients),
        "qr_pair_url": f"{base_url}/?pin={STATE.pin}",
        "qr_app_url": f"{base_url}/app",
        "qr_pair_matrix": make_qr_matrix(f"{base_url}/?pin={STATE.pin}"),
        "qr_app_matrix": make_qr_matrix(f"{base_url}/app"),
        "tools": {
            "ydotool": bool(shutil.which("ydotool")),
            "wl_clipboard": bool(shutil.which("wl-copy")),
            "grim": bool(shutil.which("grim")),
            "wpctl": bool(shutil.which("wpctl")),
            "brightnessctl": bool(shutil.which("brightnessctl")),
            "playerctl": bool(shutil.which("playerctl")),
        },
    }


_QR_CACHE: dict[str, list[str]] = {}


def make_qr_matrix(text: str) -> list[str]:
    """Genera una matriz QR real ISO/IEC 18004 usando qrencode."""
    if text in _QR_CACHE:
        return _QR_CACHE[text]
    if shutil.which("qrencode"):
        rc, out = run_cmd(["qrencode", "-t", "ASCII", "-m", "0", text], timeout=2.0)
        if rc == 0 and out:
            rows = []
            for line in out.decode("utf-8", errors="ignore").splitlines():
                if not line.strip():
                    continue
                row = "".join("1" if line[i : i + 2] == "##" else "0" for i in range(0, len(line), 2))
                rows.append(row)
            if rows:
                _QR_CACHE[text] = rows
                return rows
    return []


def capture_screen_jpeg_or_png() -> tuple[bytes, str]:
    """Captura pantalla actual en Wayland usando grim y actualiza resolución."""
    if shutil.which("grim"):
        rc, data = run_cmd(["grim", "-t", "jpeg", "-q", "75", "-"], timeout=2.0)
        if rc == 0 and data:
            try:
                import io
                from PIL import Image
                with Image.open(io.BytesIO(data)) as im:
                    STATE.screen_w, STATE.screen_h = im.size
            except Exception:
                pass
            return data, "image/jpeg"
        rc2, data2 = run_cmd(["grim", "-t", "png", "-"], timeout=2.0)
        if rc2 == 0 and data2:
            return data2, "image/png"
    return b"", "application/octet-stream"


def execute_input_action(msg: dict[str, Any]) -> dict[str, Any]:
    """Ejecuta eventos remotos de ratón, teclado y control hardware en Wayland."""
    action = str(msg.get("action", ""))

    if action == "move_rel":
        dx = int(round(float(msg.get("dx", 0))))
        dy = int(round(float(msg.get("dy", 0))))
        if shutil.which("ydotool") and (dx != 0 or dy != 0):
            run_cmd(["ydotool", "mousemove", "--", str(dx), str(dy)], timeout=0.5)
        return {"ok": True}

    if action == "tap_norm":
        nx = max(0.0, min(1.0, float(msg.get("nx", 0.5))))
        ny = max(0.0, min(1.0, float(msg.get("ny", 0.5))))
        btn = str(msg.get("button", "left"))
        px = int(round(nx * STATE.screen_w))
        py = int(round(ny * STATE.screen_h))
        if shutil.which("ydotool"):
            run_cmd(["ydotool", "mousemove", "--absolute", "-x", str(px), "-y", str(py)], timeout=0.5)
            time.sleep(0.03)
            run_cmd(["ydotool", "click", "0xC1" if btn == "right" else "0xC0"], timeout=0.5)
        return {"ok": True, "x": px, "y": py}

    if action == "move_abs":
        x = int(round(float(msg.get("x", 0))))
        y = int(round(float(msg.get("y", 0))))
        if shutil.which("ydotool"):
            run_cmd(["ydotool", "mousemove", "--absolute", "-x", str(x), "-y", str(y)], timeout=0.5)
        return {"ok": True}

    if action == "drag_start":
        x = int(round(float(msg.get("x", 0))))
        y = int(round(float(msg.get("y", 0))))
        if shutil.which("ydotool"):
            run_cmd(["ydotool", "mousemove", "--absolute", "-x", str(x), "-y", str(y)], timeout=0.5)
            run_cmd(["ydotool", "click", "0x40"], timeout=0.5)
            STATE.drag_active = True
        return {"ok": True}

    if action == "drag_move":
        if "x" in msg and "y" in msg and shutil.which("ydotool"):
            x = int(round(float(msg["x"])))
            y = int(round(float(msg["y"])))
            run_cmd(["ydotool", "mousemove", "--absolute", "-x", str(x), "-y", str(y)], timeout=0.5)
        return {"ok": True}

    if action == "drag_end":
        if shutil.which("ydotool"):
            run_cmd(["ydotool", "click", "0x80"], timeout=0.5)
            STATE.drag_active = False
        return {"ok": True}

    if action == "click":
        if shutil.which("ydotool"):
            run_cmd(["ydotool", "click", "0xC0"], timeout=0.5)
        return {"ok": True}

    if action == "right_click":
        if shutil.which("ydotool"):
            run_cmd(["ydotool", "click", "0xC1"], timeout=0.5)
        return {"ok": True}

    if action == "scroll":
        dy = int(round(float(msg.get("dy", 0))))
        if shutil.which("ydotool") and dy != 0:
            run_cmd(["ydotool", "mousemove", "-w", "--", "0", str(dy)], timeout=0.5)
        return {"ok": True}

    if action == "type_text":
        text = str(msg.get("text", ""))
        if text:
            if shutil.which("wtype"):
                run_cmd(["wtype", text], timeout=1.5)
            elif shutil.which("ydotool"):
                run_cmd(["ydotool", "type", "--", text], timeout=1.5)
        return {"ok": True}

    if action == "key_combo":
        combo = str(msg.get("combo", "")).lower()
        key_map = {
            "super": ["125:1", "125:0"],
            "alt_tab": ["56:1", "15:1", "15:0", "56:0"],
            "esc": ["1:1", "1:0"],
            "tab": ["15:1", "15:0"],
            "enter": ["28:1", "28:0"],
            "backspace": ["14:1", "14:0"],
            "up": ["103:1", "103:0"],
            "down": ["108:1", "108:0"],
            "left": ["105:1", "105:0"],
            "right": ["106:1", "106:0"],
            "ws_next": ["125:1", "106:1", "106:0", "125:0"],
            "ws_prev": ["125:1", "105:1", "105:0", "125:0"],
        }
        seq = key_map.get(combo)
        if seq and shutil.which("ydotool"):
            run_cmd(["ydotool", "key", *seq], timeout=0.8)
        return {"ok": True}

    if action == "volume":
        val = max(0, min(150, int(msg.get("value", 50))))
        if shutil.which("wpctl"):
            run_cmd(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", f"{val / 100.0:.2f}"], timeout=1.0)
        return {"ok": True, "volume": val}

    if action == "brightness":
        val = max(5, min(100, int(msg.get("value", 80))))
        if shutil.which("brightnessctl"):
            run_cmd(["brightnessctl", "set", f"{val}%"], timeout=1.0)
        return {"ok": True, "brightness": val}

    if action == "media":
        op = str(msg.get("op", "play-pause"))
        if op in {"play-pause", "next", "previous"} and shutil.which("playerctl"):
            run_cmd(["playerctl", op], timeout=1.0)
        return {"ok": True}

    if action == "lock":
        for locker in (["hyprlock"], ["swaylock"], ["loginctl", "lock-session"]):
            if shutil.which(locker[0]):
                subprocess.Popen(locker, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                break
        return {"ok": True}

    if action == "suspend":
        run_cmd(["systemctl", "suspend"], timeout=2.0)
        return {"ok": True}

    return {"ok": False, "error": f"Acción desconocida: {action}"}


async def send_http_response(
    writer: asyncio.StreamWriter,
    status: int,
    reason: str,
    body: bytes,
    content_type: str = "application/json; charset=utf-8",
    extra_headers: dict[str, str] | None = None,
) -> None:
    headers = {
        "Content-Type": content_type,
        "Content-Length": str(len(body)),
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Filename, X-Sha256",
        "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
        "Connection": "close",
    }
    if extra_headers:
        headers.update(extra_headers)
    head = f"HTTP/1.1 {status} {reason}\r\n" + "".join(f"{k}: {v}\r\n" for k, v in headers.items()) + "\r\n"
    writer.write(head.encode("utf-8") + body)
    await writer.drain()


def ws_encode_frame(payload: bytes, opcode: int = 0x1) -> bytes:
    """Codifica un frame WebSocket RFC 6455 (servidor -> cliente sin máscara)."""
    length = len(payload)
    header = bytearray([0x80 | opcode])
    if length < 126:
        header.append(length)
    elif length < 65536:
        header.append(126)
        header.extend(struct.pack("!H", length))
    else:
        header.append(127)
        header.extend(struct.pack("!Q", length))
    return bytes(header) + payload


async def ws_read_frame(reader: asyncio.StreamReader) -> tuple[int, bytes] | None:
    """Lee un frame WebSocket RFC 6455."""
    try:
        hdr = await reader.readexactly(2)
    except (asyncio.IncompleteReadError, ConnectionError):
        return None
    b1, b2 = hdr[0], hdr[1]
    opcode = b1 & 0x0F
    masked = bool(b2 & 0x80)
    length = b2 & 0x7F
    if length == 126:
        ext = await reader.readexactly(2)
        length = struct.unpack("!H", ext)[0]
    elif length == 127:
        ext = await reader.readexactly(8)
        length = struct.unpack("!Q", ext)[0]
    mask = await reader.readexactly(4) if masked else b""
    data = await reader.readexactly(length) if length > 0 else b""
    if masked:
        data = bytes(b ^ mask[i % 4] for i, b in enumerate(data))
    return opcode, data


async def handle_websocket(reader: asyncio.StreamReader, writer: asyncio.StreamWriter, headers: dict[str, str]) -> None:
    """Maneja conexión WebSocket persistente para telemetría e input."""
    key = headers.get("sec-websocket-key", "")
    accept = base64.b64encode(hashlib.sha1((key + WS_GUID).encode()).digest()).decode()
    resp = (
        "HTTP/1.1 101 Switching Protocols\r\n"
        "Upgrade: websocket\r\n"
        "Connection: Upgrade\r\n"
        f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
    )
    writer.write(resp.encode("utf-8"))
    await writer.drain()
    STATE.ws_clients.add(writer)

    async def telemetry_pump() -> None:
        while writer in STATE.ws_clients:
            try:
                payload = json.dumps({"type": "telemetry", "data": get_system_telemetry()}).encode("utf-8")
                writer.write(ws_encode_frame(payload, 0x1))
                await writer.drain()
                await asyncio.sleep(1.0)
            except (OSError, asyncio.CancelledError):
                break

    pump_task = asyncio.create_task(telemetry_pump())
    try:
        while True:
            frame = await ws_read_frame(reader)
            if frame is None:
                break
            opcode, data = frame
            if opcode == 0x8:
                break
            if opcode == 0x9:
                writer.write(ws_encode_frame(data, 0xA))
                await writer.drain()
                continue
            if opcode == 0x1:
                try:
                    msg = json.loads(data.decode("utf-8"))
                except (UnicodeDecodeError, json.JSONDecodeError):
                    continue
                if msg.get("action") == "hello":
                    STATE.connected_device = str(msg.get("device", "Teléfono Android"))
                    reply = {"type": "hello_ack", "telemetry": get_system_telemetry()}
                else:
                    reply = {"type": "ack", **execute_input_action(msg)}
                writer.write(ws_encode_frame(json.dumps(reply).encode("utf-8"), 0x1))
                await writer.drain()
    finally:
        pump_task.cancel()
        STATE.ws_clients.discard(writer)
        try:
            writer.close()
        except OSError:
            pass


async def handle_client(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    """Router HTTP + Upgrade WebSocket."""
    try:
        req_line_raw = await asyncio.wait_for(reader.readline(), timeout=10.0)
        if not req_line_raw:
            writer.close()
            return
        req_line = req_line_raw.decode("utf-8", errors="ignore").strip()
        parts = req_line.split(" ")
        if len(parts) < 2:
            writer.close()
            return
        method, raw_target = parts[0].upper(), parts[1]

        headers: dict[str, str] = {}
        while True:
            line = await reader.readline()
            if not line or line in (b"\r\n", b"\n"):
                break
            decoded = line.decode("utf-8", errors="ignore").strip()
            if ":" in decoded:
                k, v = decoded.split(":", 1)
                headers[k.strip().lower()] = v.strip()

        if method == "OPTIONS":
            await send_http_response(writer, 204, "No Content", b"")
            return

        if headers.get("upgrade", "").lower() == "websocket":
            await handle_websocket(reader, writer, headers)
            return

        content_length = int(headers.get("content-length", "0") or "0")
        body = await reader.readexactly(content_length) if content_length > 0 else b""

        parsed = urlparse(raw_target)
        path = parsed.path
        query = parse_qs(parsed.query)

        if method == "GET" and path == "/qr.png":
            kind = query.get("kind", ["pair"])[0]
            all_ips = get_all_local_ips()
            if STATE.preferred_ip and STATE.preferred_ip in all_ips:
                STATE.ip = STATE.preferred_ip
            else:
                STATE.ip = get_local_ip()
            base_url = STATE.tunnel_url if STATE.tunnel_url else f"http://{STATE.ip}:{PORT}"
            target_url = f"{base_url}/app" if kind == "app" else f"{base_url}/?pin={STATE.pin}"
            if shutil.which("qrencode"):
                rc, png_bytes = run_cmd(["qrencode", "-t", "PNG", "-s", "8", "-m", "2", "-o", "-", target_url], timeout=2.0)
                if rc == 0 and png_bytes:
                    await send_http_response(writer, 200, "OK", png_bytes, content_type="image/png")
                    return
            await send_http_response(writer, 503, "Unavailable", b"qrencode no disponible", content_type="text/plain")
            return

        if method == "POST" and path == "/phone_cmd":
            try:
                payload = json.loads(body.decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError):
                payload = {}
            packet = json.dumps({"type": "phone_cmd", "cmd": payload.get("cmd", ""), "value": payload.get("value", "")}).encode("utf-8")
            dead: list[asyncio.StreamWriter] = []
            for client in list(STATE.ws_clients):
                try:
                    client.write(ws_encode_frame(packet, 0x1))
                except OSError:
                    dead.append(client)
            for d in dead:
                STATE.ws_clients.discard(d)
            await send_http_response(writer, 200, "OK", json.dumps({"ok": True, "clients": len(STATE.ws_clients)}).encode("utf-8"))
            return

        if method == "GET" and path == "/messages":
            await send_http_response(writer, 200, "OK", json.dumps({"messages": STATE.messages}).encode("utf-8"))
            return

        if method == "POST" and path == "/messages":
            try:
                payload = json.loads(body.decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError):
                payload = {}
            text = str(payload.get("text", "")).strip()
            sender = str(payload.get("sender", "PC"))
            if text:
                entry = {"sender": sender, "text": text, "time": time.strftime("%H:%M")}
                STATE.messages.insert(0, entry)
                STATE.messages = STATE.messages[:50]
                pkt = json.dumps({"type": "phone_cmd", "cmd": "message", "value": f"{sender}: {text}"}).encode("utf-8")
                for client in list(STATE.ws_clients):
                    try:
                        client.write(ws_encode_frame(pkt, 0x1))
                    except OSError:
                        pass
            await send_http_response(writer, 200, "OK", json.dumps({"ok": True, "messages": STATE.messages}).encode("utf-8"))
            return

        if method == "POST" and path == "/tunnel":
            try:
                payload = json.loads(body.decode("utf-8"))
                enable = bool(payload.get("enable", True))
            except (UnicodeDecodeError, json.JSONDecodeError):
                enable = True
            url = STATE.start_tunnel() if enable else ""
            if not enable:
                STATE.stop_tunnel()
            await send_http_response(writer, 200, "OK", json.dumps({"ok": True, "tunnel_url": url}).encode("utf-8"))
            return

        if method == "POST" and path == "/select_ip":
            try:
                payload = json.loads(body.decode("utf-8"))
                ip_sel = str(payload.get("ip", "")).strip()
            except (UnicodeDecodeError, json.JSONDecodeError):
                ip_sel = ""
            STATE.preferred_ip = ip_sel
            if ip_sel:
                STATE.ip = ip_sel
            await send_http_response(writer, 200, "OK", json.dumps({"ok": True, "ip": STATE.ip}).encode("utf-8"))
            return

        if method == "GET" and path == "/manifest.webmanifest":
            manifest = {
                "name": "Aphelio Connect",
                "short_name": "Aphelio",
                "start_url": "/",
                "display": "standalone",
                "background_color": "#0a0b0f",
                "theme_color": "#0a0b0f",
            }
            await send_http_response(writer, 200, "OK", json.dumps(manifest).encode("utf-8"), content_type="application/manifest+json; charset=utf-8")
            return

        if method == "GET" and path == "/app/aphelio-connect.apk":
            apk_path = STATE_DIR / "aphelio-connect.apk"
            if apk_path.is_file():
                data = apk_path.read_bytes()
                await send_http_response(
                    writer,
                    200,
                    "OK",
                    data,
                    content_type="application/vnd.android.package-archive",
                    extra_headers={"Content-Disposition": 'attachment; filename="aphelio-connect.apk"'},
                )
            else:
                await send_http_response(writer, 404, "Not Found", b'{"ok":false,"error":"APK no compilado aun"}')
            return

        if method == "GET" and path == "/app":
            apk_exists = (STATE_DIR / "aphelio-connect.apk").is_file()
            apk_btn = (
                '<a class="btn primary" href="/app/aphelio-connect.apk">Descargar APK Android</a>'
                if apk_exists
                else '<div class="note">El APK nativo aún no está compilado en este PC; puedes instalar la Web App directa o abrirla ahora mismo:</div>'
            )
            html = f"""<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<link rel="manifest" href="/manifest.webmanifest"><title>Aphelio Connect App</title>
<style>
body{{margin:0;background:#0a0b0f;color:#f4f4f5;font-family:system-ui,-apple-system,sans-serif;display:flex;min-height:100vh;align-items:center;justify-content:center;padding:20px}}
.card{{width:100%;max-width:400px;background:#0f1117;border:1px solid rgba(255,255,255,.09);border-radius:16px;padding:24px;box-sizing:border-box}}
h1{{font-size:19px;margin:0 0 8px}}p,.note{{font-size:13px;color:#a1a1aa;line-height:1.5;margin:0 0 16px}}
.btn{{display:block;text-align:center;padding:12px 16px;border-radius:999px;text-decoration:none;font-size:13px;font-weight:600;margin-top:10px;border:1px solid rgba(255,255,255,.14);color:#f4f4f5}}
.primary{{background:#f4f4f5;color:#0b0c10;border:none}}
</style></head><body><div class="card">
<h1>Aphelio Connect Mobile</h1>
<p>Conecta tu teléfono con <b>{STATE.hostname}</b> ({STATE.ip}:{PORT}) sin cables.</p>
{apk_btn}
<a class="btn primary" href="/?pin={STATE.pin}">Abrir App Móvil Ahora (PIN {STATE.pin})</a>
<p class="note" style="margin-top:14px">En Chrome Android: abre el menú (⋮) → <b>Añadir a pantalla de inicio</b> para instalarla como app.</p>
</div></body></html>"""
            await send_http_response(writer, 200, "OK", html.encode("utf-8"), content_type="text/html; charset=utf-8")
            return

        if method == "GET" and path == "/":
            html = f"""<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<link rel="manifest" href="/manifest.webmanifest"><title>Aphelio Connect</title>
<style>
:root{{--bg:#0a0b0f;--card:rgba(255,255,255,.025);--bd:rgba(255,255,255,.08);--fg:#f4f4f5;--mut:#71717a;--em:#34d399}}
*{{box-sizing:border-box;-webkit-tap-highlight-color:transparent}}
body{{margin:0;background:var(--bg);color:var(--fg);font-family:system-ui,-apple-system,sans-serif;display:flex;flex-direction:column;height:100dvh;overflow:hidden}}
header{{height:52px;padding:0 16px;border-bottom:1px solid var(--bd);display:flex;align-items:center;gap:10px;background:#050608;flex-shrink:0}}
.dot{{width:7px;height:7px;border-radius:50%;background:var(--mut);transition:.2s}}.dot.on{{background:var(--em);box-shadow:0 0 8px rgba(52,211,153,.5)}}
.h-title{{font-size:14px;font-weight:600;letter-spacing:-.01em}}
.h-pill{{margin-left:auto;font-size:11px;color:var(--mut);font-family:ui-monospace,monospace}}
.h-app{{font-size:11px;color:var(--em);text-decoration:none;border:1px solid rgba(52,211,153,.3);padding:4px 10px;border-radius:999px}}
main{{flex:1;overflow-y:auto;padding:14px}}
.pane{{display:none;flex-direction:column;gap:14px;min-height:100%}}.pane.active{{display:flex}}
.card{{background:var(--card);border:1px solid var(--bd);border-radius:14px;padding:14px}}
.scr-wrap{{position:relative;border-radius:12px;overflow:hidden;border:1px solid var(--bd);background:#000;touch-action:none}}
img#scr{{width:100%;display:block;user-select:none}}
.tap-ring{{position:absolute;width:24px;height:24px;border-radius:50%;border:2px solid var(--em);transform:translate(-50%,-50%) scale(.4);opacity:0;pointer-events:none;transition:transform .28s ease-out,opacity .28s ease-out}}
.tap-ring.show{{transform:translate(-50%,-50%) scale(1.2);opacity:1}}
.hint{{font-size:11px;color:var(--mut);text-align:center}}
.keys{{display:flex;gap:8px;overflow-x:auto;padding-bottom:2px}}
.btn{{background:rgba(255,255,255,.05);color:var(--fg);border:1px solid var(--bd);border-radius:10px;padding:10px 14px;font-size:12px;font-weight:500;cursor:pointer;white-space:nowrap}}
.btn:active{{background:rgba(255,255,255,.12)}}
.btn.primary{{background:var(--fg);color:#0b0c10;border:none;font-weight:600;border-radius:999px;padding:12px 18px;width:100%}}
.btn.em{{background:rgba(52,211,153,.14);color:var(--em);border-color:rgba(52,211,153,.35)}}
.pad{{flex:1;min-height:280px;border:1px solid var(--bd);border-radius:16px;background:radial-gradient(circle at center,rgba(255,255,255,.025),transparent 70%);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;color:var(--mut);font-size:12px;touch-action:none;text-align:center}}
.row{{display:flex;gap:8px;align-items:center}}
.row .btn{{flex:1}}
.txt-in{{flex:1;background:rgba(255,255,255,.04);border:1px solid var(--bd);border-radius:10px;padding:10px 12px;color:var(--fg);font-size:13px;outline:none}}
.file-pick{{display:flex;flex-direction:column;gap:10px}}
.file-label{{display:flex;align-items:center;justify-content:center;gap:8px;padding:13px;border-radius:12px;background:var(--fg);color:#0b0c10;font-weight:600;font-size:13px;cursor:pointer}}
.f-item{{display:flex;align-items:center;gap:10px;padding:10px 12px;border:1px solid var(--bd);border-radius:12px;background:var(--card)}}
.f-badge{{font-family:ui-monospace,monospace;font-size:10px;padding:4px 6px;border-radius:6px;background:rgba(255,255,255,.06);color:#a1a1aa;flex-shrink:0}}
.f-meta{{flex:1;min-width:0}}
.f-name{{font-size:13px;font-weight:500;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
.f-size{{font-size:11px;color:var(--mut);font-family:ui-monospace,monospace}}
.f-dl{{font-size:12px;color:var(--em);text-decoration:none;font-weight:600;padding:6px 10px;border:1px solid rgba(52,211,153,.3);border-radius:8px;flex-shrink:0}}
.slider-row{{display:flex;justify-content:space-between;font-size:12px;color:#a1a1aa;margin-bottom:6px}}
input[type=range]{{-webkit-appearance:none;width:100%;height:5px;border-radius:3px;background:rgba(255,255,255,.12);outline:none;margin-bottom:14px}}
input[type=range]::-webkit-slider-thumb{{-webkit-appearance:none;width:18px;height:18px;border-radius:50%;background:var(--fg);border:2px solid #0a0b0f}}
.grid2{{display:grid;grid-template-columns:1fr 1fr;gap:8px}}
nav{{height:60px;display:flex;border-top:1px solid var(--bd);background:#050608;flex-shrink:0}}
nav button{{flex:1;border:none;background:transparent;color:var(--mut);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font-size:10px;padding:0}}
nav button.active{{color:var(--fg)}}
nav svg{{width:18px;height:18px;stroke:currentColor;fill:none;stroke-width:1.75;stroke-linecap:round;stroke-linejoin:round}}
</style></head><body>
<header>
  <div id="dot" class="dot"></div>
  <span class="h-title">{STATE.hostname}</span>
  <a id="openApp" class="h-app" href="#">App</a>
  <span id="st" class="h-pill">Conectando...</span>
</header>
<main>
  <section id="p0" class="pane active">
    <div class="scr-wrap" id="scrWrap">
      <img id="scr" alt="Pantalla PC">
      <div id="tapRing" class="tap-ring"></div>
    </div>
    <div class="hint">Toca cualquier punto de la pantalla para hacer clic en el PC • Mantén 0.4s = Clic Der.</div>
    <div class="keys">
      <button class="btn" onclick="act({{action:'key_combo',combo:'super'}})">Super</button>
      <button class="btn" onclick="act({{action:'key_combo',combo:'alt_tab'}})">Alt+Tab</button>
      <button class="btn" onclick="act({{action:'key_combo',combo:'ws_prev'}})">WS -</button>
      <button class="btn" onclick="act({{action:'key_combo',combo:'ws_next'}})">WS +</button>
      <button class="btn" onclick="act({{action:'key_combo',combo:'esc'}})">Esc</button>
    </div>
  </section>

  <section id="p1" class="pane">
    <div id="pad" class="pad">
      <div style="color:#f4f4f5;font-weight:500">Trackpad Wayland</div>
      <div>Desliza para mover · Toque = Clic · Mantener = Clic Der.</div>
    </div>
    <div class="row">
      <button class="btn" onclick="act({{action:'click'}})">Clic Izq</button>
      <button class="btn" onclick="act({{action:'scroll',dy:-3}})">Scroll ↑</button>
      <button class="btn" onclick="act({{action:'scroll',dy:3}})">Scroll ↓</button>
      <button class="btn" onclick="act({{action:'right_click'}})">Clic Der</button>
    </div>
    <div class="row">
      <input id="txt" class="txt-in" placeholder="Escribir texto en el PC...">
      <button class="btn em" style="flex:0 0 auto" onclick="sendTxt()">Enviar</button>
    </div>
  </section>

  <section id="p2" class="pane">
    <div class="card file-pick">
      <label class="file-label">
        <span>Elegir Fotos, Videos o Archivos</span>
        <input id="up" type="file" multiple style="display:none" onchange="sendFiles()">
      </label>
      <div id="flist" style="font-size:12px;color:var(--em);text-align:center">Transferencia directa sin pérdida + SHA-256</div>
    </div>
    <div class="row" style="justify-content:space-between">
      <span style="font-size:12px;color:#a1a1aa">Archivos en el PC (~/Descargas/AphelioConnect)</span>
      <button class="btn" style="flex:0 0 auto;padding:6px 10px" onclick="loadFiles()">Actualizar</button>
    </div>
    <div id="rfiles" style="display:flex;flex-direction:column;gap:8px"></div>
  </section>

  <section id="p3" class="pane">
    <div class="card">
      <div class="slider-row"><span>Volumen</span><span id="volTxt">80%</span></div>
      <input id="vol" type="range" min="0" max="150" value="80" oninput="volTxt.textContent=this.value+'%'" onchange="act({{action:'volume',value:+this.value}})">
      <div class="slider-row"><span>Brillo</span><span id="briTxt">80%</span></div>
      <input id="bri" type="range" min="5" max="100" value="80" oninput="briTxt.textContent=this.value+'%'" onchange="act({{action:'brightness',value:+this.value}})">
    </div>
    <div class="card">
      <div id="mTitle" style="font-size:13px;font-weight:500;margin-bottom:2px">Multimedia</div>
      <div id="mArt" style="font-size:11px;color:var(--mut);margin-bottom:10px">AphelioOS</div>
      <div class="row">
        <button class="btn" onclick="act({{action:'media',op:'previous'}})">Anterior</button>
        <button class="btn em" onclick="act({{action:'media',op:'play-pause'}})">Play / Pausa</button>
        <button class="btn" onclick="act({{action:'media',op:'next'}})">Siguiente</button>
      </div>
    </div>
    <div class="grid2">
      <button class="btn" onclick="window.open('/screenshot','_blank')">Guardar Captura</button>
      <button class="btn" onclick="syncClip()">Sinc. Portapapeles</button>
      <button class="btn" onclick="act({{action:'lock'}})">Bloquear PC</button>
      <button class="btn" onclick="act({{action:'suspend'}})">Suspender PC</button>
    </div>
  </section>
</main>
<nav>
  <button class="active" onclick="tab(0,this)"><svg viewBox="0 0 24 24"><rect x="2" y="3" width="20" height="14" rx="2"/><path d="M8 21h8M12 17v4"/></svg>Ver PC</button>
  <button onclick="tab(1,this)"><svg viewBox="0 0 24 24"><rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 15h18"/></svg>Trackpad</button>
  <button onclick="tab(2,this)"><svg viewBox="0 0 24 24"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><path d="M14 2v6h6"/></svg>Archivos</button>
  <button onclick="tab(3,this)"><svg viewBox="0 0 24 24"><path d="M4 21v-7M4 10V3M12 21v-9M12 8V3M20 21v-5M20 12V3M1 14h6M9 8h6M17 16h6"/></svg>Control</button>
</nav>
<script>
let ws,curTab=0,lx=0,ly=0,pressTimer=null,longFired=false;
document.getElementById('openApp').href='aphelio://connect?url='+encodeURIComponent(location.href);
if(window.AphelioBridge)document.getElementById('openApp').style.display='none';
function tab(i,b){{curTab=i;document.querySelectorAll('.pane').forEach((e,k)=>e.classList.toggle('active',k===i));document.querySelectorAll('nav button').forEach(e=>e.classList.remove('active'));b.classList.add('active');if(i===2)loadFiles();}}
function act(o){{if(ws&&ws.readyState===1)ws.send(JSON.stringify(o));else fetch('/action',{{method:'POST',body:JSON.stringify(o)}});}}
function setOnline(ram){{document.getElementById('dot').classList.add('on');document.getElementById('st').textContent=ram||'En línea';}}
function playChime(){{try{{const ctx=new(window.AudioContext||window.webkitAudioContext)();[523.25,659.25,783.99].forEach((f,i)=>{{const o=ctx.createOscillator(),g=ctx.createGain();o.type='sine';o.frequency.value=f;g.gain.setValueAtTime(0.18,ctx.currentTime+i*0.14);g.gain.exponentialRampToValueAtTime(0.001,ctx.currentTime+i*0.14+0.35);o.connect(g);g.connect(ctx.destination);o.start(ctx.currentTime+i*0.14);o.stop(ctx.currentTime+i*0.14+0.36);}});}}catch(_){{}}}}
function showBanner(msg){{let b=document.getElementById('pcBanner');if(!b){{b=document.createElement('div');b.id='pcBanner';b.style.cssText='position:fixed;top:60px;left:14px;right:14px;background:#0f1117;border:1px solid #34d399;color:#f4f4f5;padding:12px 14px;border-radius:12px;font-size:13px;z-index:99;box-shadow:0 8px 24px rgba(0,0,0,.6)';document.body.appendChild(b);}}b.textContent=msg;b.style.display='block';clearTimeout(window._bt);window._bt=setTimeout(()=>b.style.display='none',4500);}}
async function init(){{
  const p=new URLSearchParams(location.search).get('pin')||'{STATE.pin}';
  const pr=await fetch('/pair',{{method:'POST',body:JSON.stringify({{pin:p,device:'Aphelio Mobile'}})}});
  if(pr.ok)setOnline('En línea');
  ws=new WebSocket((location.protocol==='https:'?'wss://':'ws://')+location.host+'/ws');
  ws.onopen=()=>{{setOnline('En línea');ws.send(JSON.stringify({{action:'hello',device:'Aphelio Mobile'}}));}};
  ws.onmessage=e=>{{const m=JSON.parse(e.data);if(m.type==='telemetry'){{const d=m.data;setOnline(d.ram_used_gb+'/'+d.ram_total_gb+' GB');vol.value=d.volume;volTxt.textContent=d.volume+'%';bri.value=d.brightness;briTxt.textContent=d.brightness+'%';mTitle.textContent=d.media_title;mArt.textContent=d.media_artist;}}else if(m.type==='phone_cmd'){{if(m.cmd==='ring'){{if(navigator.vibrate)navigator.vibrate([300,120,300,120,500]);playChime();showBanner('Buscando teléfono desde PC');}}else if(m.cmd==='vibrate'){{if(navigator.vibrate)navigator.vibrate([220,100,220]);showBanner('Pulso recibido desde PC');}}else if(m.cmd==='message'){{playChime();showBanner(m.value);}}else if(m.cmd==='open_url'&&m.value){{window.open(m.value,'_blank');}}else if(m.cmd==='clipboard'&&m.value){{if(navigator.clipboard)navigator.clipboard.writeText(m.value).catch(()=>{{}});showBanner('Portapapeles actualizado desde PC');}}}}}};
}}
setInterval(()=>{{if(curTab===0)document.getElementById('scr').src='/screenshot?t='+Date.now();}},420);
const scr=document.getElementById('scr'),ring=document.getElementById('tapRing');
let sx=0,sy=0;
function showRing(x,y){{ring.style.left=x+'px';ring.style.top=y+'px';ring.classList.remove('show');void ring.offsetWidth;ring.classList.add('show');setTimeout(()=>ring.classList.remove('show'),300);}}
scr.addEventListener('touchstart',e=>{{e.preventDefault();longFired=false;const t=e.touches[0],r=scr.getBoundingClientRect();sx=t.clientX;sy=t.clientY;const nx=(t.clientX-r.left)/r.width,ny=(t.clientY-r.top)/r.height;pressTimer=setTimeout(()=>{{longFired=true;showRing(t.clientX-r.left,t.clientY-r.top);act({{action:'tap_norm',nx,ny,button:'right'}});}},420);}},{{passive:false}});
scr.addEventListener('touchmove',e=>{{const t=e.touches[0];if(Math.hypot(t.clientX-sx,t.clientY-sy)>12)clearTimeout(pressTimer);}},{{passive:true}});
scr.addEventListener('touchend',e=>{{e.preventDefault();clearTimeout(pressTimer);if(longFired)return;const t=e.changedTouches[0],r=scr.getBoundingClientRect();if(Math.hypot(t.clientX-sx,t.clientY-sy)>14)return;const nx=(t.clientX-r.left)/r.width,ny=(t.clientY-r.top)/r.height;showRing(t.clientX-r.left,t.clientY-r.top);act({{action:'tap_norm',nx,ny,button:'left'}});}},{{passive:false}});
scr.addEventListener('click',e=>{{if('ontouchstart' in window)return;const r=scr.getBoundingClientRect();const nx=(e.clientX-r.left)/r.width,ny=(e.clientY-r.top)/r.height;showRing(e.clientX-r.left,e.clientY-r.top);act({{action:'tap_norm',nx,ny,button:'left'}});}});
const pad=document.getElementById('pad');
pad.addEventListener('touchstart',e=>{{lx=e.touches[0].clientX;ly=e.touches[0].clientY;}});
pad.addEventListener('touchmove',e=>{{e.preventDefault();const x=e.touches[0].clientX,y=e.touches[0].clientY;act({{action:'move_rel',dx:(x-lx)*1.9,dy:(y-ly)*1.9}});lx=x;ly=y;}},{{passive:false}});
pad.addEventListener('click',()=>act({{action:'click'}}));
function sendTxt(){{const i=document.getElementById('txt');if(!i.value)return;act({{action:'type_text',text:i.value}});i.value='';}}
function badge(n){{const ext=(n.split('.').pop()||'').toUpperCase();if(['JPG','JPEG','PNG','WEBP','DNG'].includes(ext))return 'IMG';if(['MP4','MKV','MOV','WEBM'].includes(ext))return 'VID';if(['PDF','DOC','DOCX','TXT'].includes(ext))return 'DOC';return ext.slice(0,4)||'FILE';}}
async function loadFiles(){{const r=await fetch('/files');const d=await r.json();const box=document.getElementById('rfiles');box.innerHTML=(d.files||[]).map(f=>`<div class="f-item"><span class="f-badge">${{badge(f.name)}}</span><div class="f-meta"><div class="f-name">${{f.name}}</div><div class="f-size">${{(f.size/1048576).toFixed(2)}} MB</div></div><a class="f-dl" href="/download?name=${{encodeURIComponent(f.name)}}">Descargar</a></div>`).join('');}}
async function sendFiles(){{const inp=document.getElementById('up'),out=document.getElementById('flist');for(const f of inp.files){{out.textContent='Enviando '+f.name+'...';const t0=performance.now(),b=await f.arrayBuffer();const res=await fetch('/upload',{{method:'POST',headers:{{'X-Filename':encodeURIComponent(f.name)}},body:b}});const dt=Math.max(0.01,(performance.now()-t0)/1000),mbps=((f.size/1048576)/dt).toFixed(1),j=await res.json();out.textContent=`${{f.name}} · ${{mbps}} MB/s · SHA-256 ${{j.sha256.slice(0,8)}} OK`;}}loadFiles();}}
async function syncClip(){{const r=await fetch('/clipboard');const d=await r.json();if(d.text&&navigator.clipboard)try{{await navigator.clipboard.writeText(d.text);}}catch(_){{}}alert('Portapapeles del PC: '+(d.text||'(vacío)'));}}
loadFiles();
init();
</script></body></html>"""
            await send_http_response(writer, 200, "OK", html.encode("utf-8"), content_type="text/html; charset=utf-8")
            return

        if method == "GET" and path == "/status":
            data = get_system_telemetry()
            await send_http_response(writer, 200, "OK", json.dumps(data).encode("utf-8"))
            return

        if method == "POST" and path == "/pair":
            try:
                payload = json.loads(body.decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError):
                payload = {}
            pin = str(payload.get("pin", ""))
            device = str(payload.get("device", "Teléfono Android"))
            if pin != STATE.pin:
                await send_http_response(
                    writer,
                    403,
                    "Forbidden",
                    json.dumps({"ok": False, "error": "PIN incorrecto"}).encode("utf-8"),
                )
                return
            token = make_token(device)
            STATE.paired_tokens.add(token)
            STATE.connected_device = device
            await send_http_response(
                writer,
                200,
                "OK",
                json.dumps({"ok": True, "token": token, "host": STATE.hostname, "ip": STATE.ip}).encode("utf-8"),
            )
            return

        if method == "GET" and path == "/files":
            files_list = []
            for p in sorted(DOWNLOAD_DIR.iterdir(), key=lambda x: x.stat().st_mtime, reverse=True):
                if p.is_file():
                    st = p.stat()
                    files_list.append({"name": p.name, "size": st.st_size, "mtime": int(st.st_mtime)})
            await send_http_response(
                writer,
                200,
                "OK",
                json.dumps({"files": files_list, "transfers": STATE.transfers}).encode("utf-8"),
            )
            return

        if method == "POST" and path == "/upload":
            raw_name = headers.get("x-filename") or (query.get("filename", ["archivo.bin"])[0])
            safe_name = Path(unquote(raw_name)).name or f"archivo_{int(time.time())}.bin"
            dest = DOWNLOAD_DIR / safe_name
            dest.write_bytes(body)
            digest = hashlib.sha256(body).hexdigest()
            expected_sha = headers.get("x-sha256", "").lower()
            verified = not expected_sha or expected_sha == digest
            STATE.record_transfer(safe_name, len(body), digest, "received")
            if shutil.which("notify-send"):
                subprocess.Popen(
                    ["notify-send", "Aphelio Connect", f"Archivo recibido: {safe_name}"],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
            await send_http_response(
                writer,
                200,
                "OK",
                json.dumps({"ok": True, "filename": safe_name, "size": len(body), "sha256": digest, "verified": verified}).encode("utf-8"),
            )
            return

        if method == "GET" and path == "/download":
            name = Path(unquote(query.get("name", [""])[0])).name
            target = DOWNLOAD_DIR / name
            if not name or not target.is_file():
                await send_http_response(writer, 404, "Not Found", b'{"ok":false,"error":"No encontrado"}')
                return
            data = target.read_bytes()
            mime = mimetypes.guess_type(target.name)[0] or "application/octet-stream"
            sha = hashlib.sha256(data).hexdigest()
            await send_http_response(
                writer,
                200,
                "OK",
                data,
                content_type=mime,
                extra_headers={
                    "Content-Disposition": f'attachment; filename="{target.name}"',
                    "X-Sha256": sha,
                },
            )
            return

        if method == "GET" and path == "/clipboard":
            clip = ""
            if shutil.which("wl-paste"):
                rc, out = run_cmd(["wl-paste", "-n"], timeout=1.5)
                if rc == 0:
                    clip = out.decode("utf-8", errors="ignore")
            await send_http_response(writer, 200, "OK", json.dumps({"text": clip}).encode("utf-8"))
            return

        if method == "POST" and path == "/clipboard":
            try:
                payload = json.loads(body.decode("utf-8"))
                text = str(payload.get("text", ""))
            except (UnicodeDecodeError, json.JSONDecodeError):
                text = ""
            if text and shutil.which("wl-copy"):
                run_cmd(["wl-copy"], input_bytes=text.encode("utf-8"), timeout=1.5)
            await send_http_response(writer, 200, "OK", json.dumps({"ok": True}).encode("utf-8"))
            return

        if method == "GET" and path == "/screenshot":
            img, mime = capture_screen_jpeg_or_png()
            if not img:
                await send_http_response(writer, 503, "Unavailable", b'{"ok":false,"error":"grim no disponible"}')
                return
            await send_http_response(writer, 200, "OK", img, content_type=mime)
            return

        if method == "POST" and path == "/action":
            try:
                payload = json.loads(body.decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError):
                payload = {}
            res = execute_input_action(payload)
            await send_http_response(writer, 200, "OK", json.dumps(res).encode("utf-8"))
            return

        await send_http_response(writer, 404, "Not Found", b'{"ok":false,"error":"Ruta no encontrada"}')
    except Exception:
        pass
    finally:
        try:
            writer.close()
        except OSError:
            pass


async def main() -> None:
    global PORT
    STATE.start_mdns()
    active_port = PORT
    server = None
    for candidate in (PORT, PORT + 1, PORT + 2, 0):
        try:
            server = await asyncio.start_server(handle_client, HOST, candidate)
            sock = server.sockets[0]
            active_port = int(sock.getsockname()[1])
            break
        except OSError:
            continue
    if server is None:
        raise RuntimeError("No se pudo abrir ningún puerto para Aphelio Connect Bridge")

    PORT = active_port
    info = {"ip": STATE.ip, "port": active_port, "pin": STATE.pin, "hostname": STATE.hostname}
    try:
        (STATE_DIR / "bridge.json").write_text(json.dumps(info), encoding="utf-8")
    except OSError:
        pass
    print(f"[Aphelio Connect Bridge] Escuchando en http://{STATE.ip}:{active_port} (PIN {STATE.pin})", flush=True)
    import threading
    threading.Thread(target=STATE.start_tunnel, daemon=True).start()
    try:
        async with server:
            await server.serve_forever()
    finally:
        STATE.stop_tunnel()
        STATE.stop_mdns()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        STATE.stop_mdns()

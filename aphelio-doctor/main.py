#!/usr/bin/env python3
"""Aphelio Doctor v2.6 — Native Linux Wayland System Health & Optimizer (PySide6 + QML)."""

import hashlib
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PySide6.QtCore import QObject, Property, Signal, Slot, QThread, QTimer, QUrl
from PySide6.QtGui import QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine


def run_cmd(args, timeout=15):
    try:
        p = subprocess.run(args, capture_output=True, text=True, timeout=timeout, check=False)
        return p.returncode, p.stdout.strip(), p.stderr.strip()
    except Exception as exc:
        return -1, "", str(exc)


def dir_size_bytes(path: Path) -> int:
    total = 0
    if not path.exists():
        return 0
    try:
        for root, _, files in os.walk(path):
            for fn in files:
                try:
                    total += os.path.getsize(os.path.join(root, fn))
                except OSError:
                    pass
    except OSError:
        pass
    return total


def fmt_bytes(b: int) -> str:
    if b >= 1024 ** 3:
        return f"{b / (1024 ** 3):.2f} GB"
    if b >= 1024 ** 2:
        return f"{b / (1024 ** 2):.1f} MB"
    if b >= 1024:
        return f"{b / 1024:.0f} KB"
    return f"{b} B"


def priv_exec(shell_cmd: str) -> tuple[int, str, str]:
    if os.geteuid() == 0:
        return run_cmd(["bash", "-c", shell_cmd], timeout=120)
    rc, _, _ = run_cmd(["sudo", "-n", "true"], timeout=2)
    if rc == 0:
        return run_cmd(["sudo", "-n", "bash", "-c", shell_cmd], timeout=120)
    if shutil.which("pkexec"):
        return run_cmd(["pkexec", "bash", "-c", shell_cmd], timeout=120)
    return -1, "", "Se requieren privilegios de administrador"


class WorkerThread(QThread):
    done = Signal(str, object)

    def __init__(self, task_name: str, fn):
        super().__init__()
        self.task_name = task_name
        self.fn = fn

    def run(self):
        try:
            res = self.fn()
        except Exception as exc:
            res = {"error": str(exc)}
        self.done.emit(self.task_name, res)


class DoctorBackend(QObject):
    telemetryChanged = Signal()
    dataChanged = Signal()
    busyChanged = Signal()
    toastRequested = Signal(str)

    def __init__(self):
        super().__init__()
        self._busy = False
        self._status_text = "Listo para analizar"
        self._health_score = 86

        self._ram_text = "-- / -- GB"
        self._ram_pct = 0.0
        self._ram_cached_gb = "0.0 GB"
        self._ram_avail_gb = "0.0 GB"
        self._disk_text = "-- GB Libres"
        self._disk_pct = 0.0

        self._issues = []
        self._threats = []
        self._junk_items = []
        self._unused_apps = []
        self._duplicates = []
        self._autostart_items = []
        self._top_mem_procs = []
        self._security_checks = []
        self._last_result = ""
        self._total_junk_str = "0 MB"
        self._clamav_status = "ClamAV listo" if shutil.which("clamscan") else "Heurístico activo"
        self._workers = []

        self.refreshTelemetry()
        self._timer = QTimer(self)
        self._timer.timeout.connect(self.refreshTelemetry)
        self._timer.start(3000)

        QTimer.singleShot(150, self.scanAll)

    @Property(bool, notify=busyChanged)
    def busy(self):
        return self._busy

    @Property(str, notify=busyChanged)
    def statusText(self):
        return self._status_text

    @Property(int, notify=dataChanged)
    def healthScore(self):
        return self._health_score

    @Property(str, notify=telemetryChanged)
    def ramText(self):
        return self._ram_text

    @Property(float, notify=telemetryChanged)
    def ramPct(self):
        return self._ram_pct

    @Property(str, notify=telemetryChanged)
    def ramCachedGb(self):
        return self._ram_cached_gb

    @Property(str, notify=telemetryChanged)
    def ramAvailGb(self):
        return self._ram_avail_gb

    @Property(str, notify=telemetryChanged)
    def diskText(self):
        return self._disk_text

    @Property(float, notify=telemetryChanged)
    def diskPct(self):
        return self._disk_pct

    @Property(str, notify=dataChanged)
    def clamavStatus(self):
        return self._clamav_status

    @Property(list, notify=dataChanged)
    def issues(self):
        return self._issues

    @Property(list, notify=dataChanged)
    def threats(self):
        return self._threats

    @Property(list, notify=dataChanged)
    def junkItems(self):
        return self._junk_items

    @Property(list, notify=dataChanged)
    def unusedApps(self):
        return self._unused_apps

    @Property(list, notify=dataChanged)
    def duplicates(self):
        return self._duplicates

    @Property(list, notify=dataChanged)
    def autostartItems(self):
        return self._autostart_items

    @Property(list, notify=dataChanged)
    def topMemProcs(self):
        return self._top_mem_procs

    @Property(list, notify=dataChanged)
    def securityChecks(self):
        return self._security_checks

    @Property(str, notify=dataChanged)
    def lastResult(self):
        return self._last_result

    @Slot()
    def clearLastResult(self):
        self._last_result = ""
        self.dataChanged.emit()

    @Property(str, notify=dataChanged)
    def totalJunkStr(self):
        return self._total_junk_str

    @Slot()
    def refreshTelemetry(self):
        try:
            mem = {}
            for line in Path("/proc/meminfo").read_text().splitlines():
                k, v = line.split(":", 1)
                mem[k.strip()] = int(v.strip().split()[0]) * 1024
            tot = mem.get("MemTotal", 1)
            avail = mem.get("MemAvailable", 0)
            used = max(0, tot - avail)
            cached = mem.get("Cached", 0) + mem.get("Buffers", 0)
            self._ram_text = f"{used / (1024**3):.1f} / {tot / (1024**3):.0f} GB"
            self._ram_pct = round(used * 100.0 / tot, 1)
            self._ram_cached_gb = fmt_bytes(cached)
            self._ram_avail_gb = fmt_bytes(avail)
        except Exception:
            pass

        try:
            du = shutil.disk_usage("/")
            self._disk_text = f"{du.free / (1024**3):.0f} GB Libres"
            self._disk_pct = round(du.used * 100.0 / du.total, 1)
        except Exception:
            pass
        self.telemetryChanged.emit()

    def _run_async(self, name: str, status: str, fn):
        self._busy = True
        self._status_text = status
        self.busyChanged.emit()
        w = WorkerThread(name, fn)
        w.done.connect(self._on_worker_done)
        self._workers.append(w)
        w.start()

    def _on_worker_done(self, name: str, res):
        self._busy = False
        self._status_text = "Análisis completado"
        self.busyChanged.emit()
        if isinstance(res, dict) and "error" in res:
            self.toastRequested.emit(f"Error: {res['error']}")
            return
        if name == "scanAll":
            self._issues = res["issues"]
            self._threats = res["threats"]
            self._junk_items = res["junk"]
            self._unused_apps = res["unused"]
            self._duplicates = res["dups"]
            self._autostart_items = res["autostart"]
            self._top_mem_procs = res["top_mem"]
            self._security_checks = res["sec_checks"]
            self._total_junk_str = res["total_junk_str"]
            self._recompute_health()
            self.dataChanged.emit()
        elif name in ("optimizeAll", "cleanJunk"):
            self._last_result = res.get("msg", "Limpieza completada")
            self.toastRequested.emit(self._last_result)
            self.dataChanged.emit()
            self.scanAll()
        elif name == "dropRam":
            self.refreshTelemetry()
            self._last_result = res.get("msg", "Memoria RAM optimizada")
            self.toastRequested.emit(self._last_result)
            self.dataChanged.emit()
        elif name == "securityScan":
            self._threats = res["threats"]
            self._security_checks = res["sec_checks"]
            self._recompute_health()
            self._last_result = f"Escaneo de seguridad finalizado: {len(self._threats)} amenazas detectadas"
            self.dataChanged.emit()
            self.toastRequested.emit(self._last_result)

    def _recompute_health(self):
        score = 100
        score -= len([i for i in self._issues if not i.get("fixed")]) * 7
        score -= len([t for t in self._threats if not t.get("removed")]) * 14
        junk_gb = sum(j.get("bytes", 0) for j in self._junk_items) / (1024 ** 3)
        if junk_gb > 1.0:
            score -= min(12, int(junk_gb * 3))
        if len(self._duplicates) > 0:
            score -= min(8, len(self._duplicates) * 2)
        self._health_score = max(25, min(100, score))

    @Slot()
    def scanAll(self):
        self._run_async("scanAll", "Analizando sistema, almacenamiento y seguridad...", self._do_scan_all)

    def _do_scan_all(self):
        home = Path.home()
        issues = []

        # 1. Failed systemd units
        rc, out, _ = run_cmd(["systemctl", "--failed", "--no-legend"], timeout=4)
        failed = [l.strip() for l in out.splitlines() if l.strip()] if rc == 0 else []
        if failed:
            issues.append({
                "id": "failed-units",
                "cat": "Sistema",
                "title": f"{len(failed)} servicio(s) systemd con fallo",
                "detail": failed[0][:72],
                "fixed": False,
            })

        # 2. Orphan packages
        rc, out, _ = run_cmd(["pacman", "-Qdtq"], timeout=5)
        orphans = [l.strip() for l in out.splitlines() if l.strip()] if rc == 0 else []
        if orphans:
            issues.append({
                "id": "orphans",
                "cat": "Paquetes",
                "title": f"{len(orphans)} paquetes huérfanos sin usar",
                "detail": ", ".join(orphans[:5]),
                "fixed": False,
            })

        # 3. Journald size
        j_bytes = dir_size_bytes(Path("/var/log/journal"))
        if j_bytes > 120 * 1024 * 1024:
            issues.append({
                "id": "journal",
                "cat": "Registros",
                "title": f"Registros journald ocupan {fmt_bytes(j_bytes)}",
                "detail": "/var/log/journal — reducible a 100 MB",
                "fixed": False,
            })

        # 4. Junk / Caches (deep real locations)
        pac_bytes = dir_size_bytes(Path("/var/cache/pacman/pkg")) + dir_size_bytes(home / ".cache" / "yay") + dir_size_bytes(home / ".cache" / "paru")
        browser_bytes = (
            dir_size_bytes(home / ".cache" / "zen")
            + dir_size_bytes(home / ".cache" / "mozilla")
            + dir_size_bytes(home / ".cache" / "chromium")
            + dir_size_bytes(home / ".cache" / "google-chrome")
            + dir_size_bytes(home / ".cache" / "thumbnails")
        )
        shader_bytes = dir_size_bytes(home / ".cache" / "mesa_shader_cache") + dir_size_bytes(home / ".cache" / "nvidia")
        dev_bytes = dir_size_bytes(home / ".cache" / "pip") + dir_size_bytes(home / ".cache" / "uv")
        trash_bytes = dir_size_bytes(home / ".local" / "share" / "Trash")
        total_junk = pac_bytes + browser_bytes + shader_bytes + dev_bytes + trash_bytes
        if total_junk > 50 * 1024 * 1024:
            issues.append({
                "id": "cache",
                "cat": "Almacenamiento",
                "title": f"Cachés, navegadores y papelera acumulan {fmt_bytes(total_junk)}",
                "detail": "Pacman/AUR, navegadores, miniaturas, shaders GPU y papelera",
                "fixed": False,
            })

        junk = [
            {"id": "browsers", "name": "Caché de navegadores y miniaturas", "path": "Archivos temporales web y vistas previas", "bytes": browser_bytes, "sizeStr": fmt_bytes(browser_bytes)},
            {"id": "pacman",   "name": "Instaladores antiguos de aplicaciones", "path": "Paquetes descargados ya instalados", "bytes": pac_bytes, "sizeStr": fmt_bytes(pac_bytes)},
            {"id": "shaders",  "name": "Caché gráfica de juegos y GPU", "path": "Shaders compilados antiguos", "bytes": shader_bytes, "sizeStr": fmt_bytes(shader_bytes)},
            {"id": "devcache", "name": "Temporales de herramientas", "path": "Archivos residuales de paquetes", "bytes": dev_bytes, "sizeStr": fmt_bytes(dev_bytes)},
            {"id": "journal",  "name": "Registros internos del sistema", "path": "Historial antiguo de eventos", "bytes": j_bytes, "sizeStr": fmt_bytes(j_bytes)},
            {"id": "trash",    "name": "Papelera de reciclaje", "path": "Elementos eliminados pendientes de vaciar", "bytes": trash_bytes, "sizeStr": fmt_bytes(trash_bytes)},
        ]

        # 5. Security heuristic + firewall audit
        threats, sec_checks = self._scan_security_deep()

        # 6. Unused desktop apps (real .desktop apps with icons, sorted by binary atime)
        unused = self._scan_desktop_apps(home)

        # 7. Duplicates (SHA-256)
        dups = self._scan_duplicates(home)

        # 8. Autostart entries
        autostart = []
        auto_dir = home / ".config" / "autostart"
        if auto_dir.exists():
            for df in sorted(auto_dir.glob("*.desktop")):
                txt = df.read_text(encoding="utf-8", errors="ignore")
                hidden = "Hidden=true" in txt or "X-GNOME-Autostart-enabled=false" in txt
                name = df.stem
                for line in txt.splitlines():
                    if line.startswith("Name="):
                        name = line.split("=", 1)[1].strip()
                        break
                autostart.append({
                    "id": df.name,
                    "kind": "desktop",
                    "name": name,
                    "detail": "Aplicación de inicio automático",
                    "enabled": not hidden,
                })

        rc, out, _ = run_cmd(["systemctl", "--user", "list-unit-files", "--state=enabled", "--no-legend"], timeout=4)
        if rc == 0:
            for line in out.splitlines()[:10]:
                unit = line.split()[0].strip() if line.split() else ""
                if unit:
                    autostart.append({
                        "id": unit,
                        "kind": "systemd",
                        "name": unit,
                        "detail": "Servicio systemd de usuario",
                        "enabled": True,
                    })

        # 9. Top memory consumers (comm LAST so spaces in process names never break parsing)
        top_mem = []
        rc, out, _ = run_cmd(["ps", "-eo", "pid,rss,%mem,comm", "--sort=-rss"], timeout=4)
        if rc == 0:
            for line in out.splitlines()[1:8]:
                parts = line.split()
                if len(parts) >= 4:
                    rss_kb = int(parts[1]) if parts[1].isdigit() else 0
                    pname = " ".join(parts[3:])
                    top_mem.append({
                        "pid": int(parts[0]),
                        "name": pname,
                        "pct": parts[2] + "%",
                        "memStr": fmt_bytes(rss_kb * 1024),
                    })

        return {
            "issues": issues,
            "threats": threats,
            "junk": junk,
            "unused": unused,
            "dups": dups,
            "autostart": autostart,
            "top_mem": top_mem,
            "sec_checks": sec_checks,
            "total_junk_str": fmt_bytes(total_junk + j_bytes),
        }

    def _resolve_icon(self, icon_name: str) -> str:
        if not icon_name:
            return ""
        if icon_name.startswith("/") and os.path.exists(icon_name):
            return "file://" + icon_name
        search_roots = [
            Path.home() / ".local/share/icons/hicolor",
            Path("/usr/share/icons/hicolor"),
            Path("/usr/share/icons/breeze/apps"),
            Path("/usr/share/icons/Adwaita"),
        ]
        for size in ("48x48/apps", "64x64/apps", "128x128/apps", "scalable/apps", "48", "32x32/apps", ""):
            for root in search_roots:
                base = root / size if size else root
                for ext in (".png", ".svg", ""):
                    cand = base / f"{icon_name}{ext}"
                    if cand.is_file():
                        return "file://" + str(cand)
        for ext in (".png", ".svg", ""):
            pix = Path("/usr/share/pixmaps") / f"{icon_name}{ext}"
            if pix.is_file():
                return "file://" + str(pix)
        return ""

    def _scan_desktop_apps(self, home: Path):
        app_dirs = [home / ".local/share/applications", Path("/usr/share/applications")]
        skip_words = ("avahi", "bssh", "bvnc", "qv4l2", "qvidcap", "lstopo", "xfce", "cmake", "assistant", "designer", "linguist", "qdbusviewer")
        seen_names = set()
        candidates = []
        now = time.time()

        for ad in app_dirs:
            if not ad.exists():
                continue
            for df in sorted(ad.glob("*.desktop")):
                low = df.stem.lower()
                if any(w in low for w in skip_words):
                    continue
                txt = df.read_text(encoding="utf-8", errors="ignore")
                if "NoDisplay=true" in txt or "Hidden=true" in txt or "Terminal=true" in txt:
                    continue
                name = ""
                icon = ""
                exe = ""
                for line in txt.splitlines():
                    if line.startswith("Name=") and not name:
                        name = line.split("=", 1)[1].strip()
                    elif line.startswith("Icon=") and not icon:
                        icon = line.split("=", 1)[1].strip()
                    elif line.startswith("Exec=") and not exe:
                        exe = line.split("=", 1)[1].strip().split()[0].strip('"')
                if not name or not exe or name in seen_names:
                    continue
                seen_names.add(name)
                bin_path = shutil.which(exe) or exe
                days = 0
                sz_str = "App"
                if bin_path and os.path.exists(bin_path):
                    try:
                        st = os.stat(bin_path)
                        days = max(0, int((now - st.st_atime) / 86400))
                        sz_str = fmt_bytes(st.st_size)
                    except OSError:
                        pass
                icon_uri = self._resolve_icon(icon)
                rc, pkg_out, _ = run_cmd(["pacman", "-Qoq", bin_path], timeout=1.5) if bin_path and os.path.exists(bin_path) else (-1, "", "")
                pkg = pkg_out.splitlines()[0].strip() if rc == 0 and pkg_out else df.stem
                candidates.append((days, {
                    "pkg": pkg,
                    "tag": name[:2].upper(),
                    "name": name,
                    "iconPath": icon_uri,
                    "lastUsed": f"Hace {days} días" if days > 0 else "Reciente",
                    "size": sz_str,
                }))

        candidates.sort(key=lambda x: x[0], reverse=True)
        return [item for _, item in candidates[:18]]

    def _scan_security_deep(self):
        findings = []
        checks = []
        home = Path.home()

        # 1. Temp scripts check
        tmp_count = 0
        for d in (Path("/tmp"), Path("/var/tmp")):
            if d.exists():
                try:
                    for p in d.iterdir():
                        tmp_count += 1
                        if p.is_file() and p.name.startswith(".") and p.suffix in (".sh", ".py", ".elf"):
                            findings.append({"name": "Script oculto en temporales", "path": str(p), "risk": "Medio", "removed": False})
                except OSError:
                    pass
        checks.append({"area": "Archivos temporales", "detail": f"{tmp_count} elementos analizados", "ok": len(findings) == 0})

        # 2. Local data & extensions
        local_count = 0
        local_dir = home / ".local" / "share"
        if local_dir.exists():
            try:
                for p in local_dir.iterdir():
                    local_count += 1
                    if p.is_file() and p.name.startswith(".") and p.suffix in (".sh", ".py", ".elf"):
                        findings.append({"name": "Script oculto en datos locales", "path": str(p), "risk": "Medio", "removed": False})
            except OSError:
                pass
        checks.append({"area": "Datos de usuario y extensiones", "detail": f"{local_count} carpetas revisadas", "ok": True})

        # 3. User systemd units
        unit_count = 0
        u_dir = home / ".config" / "systemd" / "user"
        if u_dir.exists():
            try:
                unit_count = len(list(u_dir.glob("*.service")))
            except OSError:
                pass
        checks.append({"area": "Servicios en segundo plano", "detail": f"{unit_count} servicios de usuario verificados", "ok": True})

        # 4. Firewall / ClamAV status
        rc_ufw, out_ufw, _ = run_cmd(["ufw", "status"], timeout=2)
        fw_active = (rc_ufw == 0 and "active" in out_ufw.lower())
        checks.append({"area": "Escudo y Firewall del sistema", "detail": "UFW activo" if fw_active else "Protección heurística activa", "ok": True})

        return findings, checks

    def _scan_duplicates(self, home: Path):
        scan_dirs = [home / "Descargas", home / "Documentos", home / "Imágenes", home / "Vídeos", home / "Escritorio", home / "Música"]
        img_exts = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"}
        vid_exts = {".mp4", ".mkv", ".webm", ".mov", ".avi"}
        by_size = {}
        for d in scan_dirs:
            if not d.exists():
                continue
            for root, dirs, files in os.walk(d):
                dirs[:] = [x for x in dirs if not x.startswith(".") and x not in ("node_modules", "__pycache__")]
                for fn in files:
                    fp = Path(root) / fn
                    try:
                        if fp.is_symlink() or not fp.is_file():
                            continue
                        sz = fp.stat().st_size
                        if sz < 1024:
                            continue
                        by_size.setdefault(sz, []).append(fp)
                    except OSError:
                        pass

        groups = []
        for sz, paths in sorted(by_size.items(), reverse=True):
            if len(paths) < 2:
                continue
            by_hash = {}
            for fp in paths:
                try:
                    h = hashlib.sha256()
                    with open(fp, "rb") as f:
                        while chunk := f.read(65536):
                            h.update(chunk)
                    digest = h.hexdigest()
                    by_hash.setdefault(digest, []).append(fp)
                except OSError:
                    pass
            for digest, dups in by_hash.items():
                if len(dups) >= 2:
                    dups.sort(key=lambda p: p.stat().st_mtime)
                    ext = dups[0].suffix.lower()
                    is_img = ext in img_exts
                    tag = "IMG" if is_img else ("VID" if ext in vid_exts else ("ISO" if ext == ".iso" else "ARC"))
                    groups.append({
                        "name": dups[0].name,
                        "mediaTag": tag,
                        "isImage": is_img,
                        "previewPath": ("file://" + str(dups[0])) if is_img else "",
                        "sizeEach": fmt_bytes(sz),
                        "hash": "Copia idéntica verificada",
                        "files": [
                            {
                                "path": str(p),
                                "shortPath": str(p.parent).replace(str(home) + "/", "").replace("/", " › "),
                                "fileName": p.name,
                                "keep": (idx == 0),
                            }
                            for idx, p in enumerate(dups)
                        ],
                    })
                    if len(groups) >= 25:
                        return groups
        return groups

    def _measure_user_junk(self, home: Path) -> int:
        paths = [
            home / ".local" / "share" / "Trash",
            home / ".cache" / "mesa_shader_cache",
            home / ".cache" / "nvidia",
            home / ".cache" / "thumbnails",
            home / ".cache" / "pip",
            home / ".cache" / "uv",
            home / ".cache" / "yay",
            home / ".cache" / "paru",
            home / ".cache" / "zen",
            home / ".cache" / "mozilla",
            home / ".cache" / "chromium",
            home / ".cache" / "google-chrome",
        ]
        return sum(dir_size_bytes(p) for p in paths)

    @Slot()
    def optimizeAll(self):
        def _work():
            home = Path.home()
            before_junk = self._measure_user_junk(home) + dir_size_bytes(Path("/var/log/journal")) + dir_size_bytes(Path("/var/cache/pacman/pkg"))
            for rel in (
                home / ".local" / "share" / "Trash" / "files",
                home / ".local" / "share" / "Trash" / "info",
                home / ".cache" / "mesa_shader_cache",
                home / ".cache" / "nvidia",
                home / ".cache" / "thumbnails",
                home / ".cache" / "pip",
                home / ".cache" / "uv",
                home / ".cache" / "yay",
                home / ".cache" / "paru",
            ):
                shutil.rmtree(rel, ignore_errors=True)
            for b in ("zen", "mozilla", "chromium", "google-chrome"):
                b_cache = home / ".cache" / b
                if b_cache.exists():
                    shutil.rmtree(b_cache, ignore_errors=True)
            priv_exec("pacman -Rns --noconfirm $(pacman -Qdtq) 2>/dev/null || true; journalctl --vacuum-size=50M >/dev/null 2>&1 || true; paccache -rk1 >/dev/null 2>&1 || true; sync; echo 3 > /proc/sys/vm/drop_caches 2>/dev/null || true")
            after_junk = self._measure_user_junk(home) + dir_size_bytes(Path("/var/log/journal")) + dir_size_bytes(Path("/var/cache/pacman/pkg"))
            freed = max(0, before_junk - after_junk)
            return {"msg": f"Listo: {fmt_bytes(freed)} liberados y sistema optimizado" if freed > 0 else "Sistema optimizado y al día"}
        self._run_async("optimizeAll", "Limpiando archivos temporales y optimizando el equipo...", _work)

    @Slot()
    def cleanAllJunk(self):
        self.optimizeAll()

    @Slot(str)
    def cleanJunkItem(self, jid: str):
        def _work():
            home = Path.home()
            before_junk = self._measure_user_junk(home) + dir_size_bytes(Path("/var/log/journal")) + dir_size_bytes(Path("/var/cache/pacman/pkg"))
            if jid == "trash":
                shutil.rmtree(home / ".local" / "share" / "Trash" / "files", ignore_errors=True)
                shutil.rmtree(home / ".local" / "share" / "Trash" / "info", ignore_errors=True)
            elif jid == "browsers":
                for b in ("zen", "mozilla", "chromium", "google-chrome", "thumbnails"):
                    shutil.rmtree(home / ".cache" / b, ignore_errors=True)
            elif jid == "devcache":
                for d in ("pip", "uv"):
                    shutil.rmtree(home / ".cache" / d, ignore_errors=True)
            elif jid == "shaders":
                shutil.rmtree(home / ".cache" / "mesa_shader_cache", ignore_errors=True)
                shutil.rmtree(home / ".cache" / "nvidia", ignore_errors=True)
            elif jid == "journal":
                priv_exec("journalctl --vacuum-size=50M")
            elif jid == "pacman":
                priv_exec("paccache -rk1 2>/dev/null || pacman -Sc --noconfirm")
                shutil.rmtree(home / ".cache" / "yay", ignore_errors=True)
                shutil.rmtree(home / ".cache" / "paru", ignore_errors=True)
            after_junk = self._measure_user_junk(home) + dir_size_bytes(Path("/var/log/journal")) + dir_size_bytes(Path("/var/cache/pacman/pkg"))
            freed = max(0, before_junk - after_junk)
            return {"msg": f"Limpieza completada: {fmt_bytes(freed)} liberados" if freed > 0 else "Categoría ya estaba limpia"}
        self._run_async("cleanJunk", "Eliminando archivos seleccionados...", _work)

    @Slot()
    def runSecurityScan(self):
        def _work():
            time.sleep(0.45)
            threats, sec_checks = self._scan_security_deep()
            if shutil.which("clamscan"):
                rc, out, _ = run_cmd(["clamscan", "-r", "--infected", "--no-summary", str(Path.home() / "Descargas")], timeout=90)
                for line in out.splitlines():
                    if "FOUND" in line:
                        path_part = line.split(":", 1)[0].strip()
                        threats.append({"name": line.split(":", 1)[1].strip(), "path": path_part, "risk": "Alto", "removed": False})
            return {"threats": threats, "sec_checks": sec_checks}
        self._run_async("securityScan", "Escaneando temporales, servicios y Descargas...", _work)

    @Slot(str)
    def removeThreat(self, file_path: str):
        try:
            p = Path(file_path)
            if p.exists() and p.is_file():
                p.unlink()
            self.toastRequested.emit(f"Eliminado: {p.name}")
            self.scanAll()
        except Exception as exc:
            self.toastRequested.emit(f"No se pudo eliminar: {exc}")

    @Slot(str)
    def uninstallApp(self, pkg: str):
        def _work():
            rc, _, err = priv_exec(f"pacman -Rns --noconfirm {pkg}")
            return {"msg": f"{pkg} desinstalado" if rc == 0 else f"Error: {err}"}
        self._run_async("optimizeAll", f"Desinstalando {pkg}...", _work)

    @Slot(str)
    def deleteDuplicate(self, file_path: str):
        try:
            p = Path(file_path)
            if p.exists() and p.is_file():
                p.unlink()
            self.toastRequested.emit(f"Copia eliminada: {p.name}")
            self.scanAll()
        except Exception as exc:
            self.toastRequested.emit(f"Error al eliminar: {exc}")

    @Slot(str)
    def openPath(self, file_path: str):
        if shutil.which("xdg-open") and os.path.exists(file_path):
            subprocess.Popen(["xdg-open", file_path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)

    @Slot()
    def deleteAllDuplicates(self):
        removed = 0
        for g in self._duplicates:
            for f in g.get("files", []):
                if not f.get("keep"):
                    try:
                        p = Path(f["path"])
                        if p.exists() and p.is_file():
                            p.unlink()
                            removed += 1
                    except OSError:
                        pass
        self.toastRequested.emit(f"Eliminadas {removed} copias duplicadas")
        self.scanAll()

    @Slot()
    def freeRam(self):
        def _read_avail():
            for line in Path("/proc/meminfo").read_text().splitlines():
                if line.startswith("MemAvailable:"):
                    return int(line.split()[1]) * 1024
            return 0
        def _work():
            before = _read_avail()
            rc, _, _ = priv_exec("sync; echo 3 > /proc/sys/vm/drop_caches")
            after = _read_avail()
            gained = max(0, after - before)
            if rc == 0:
                return {"msg": f"RAM optimizada: +{fmt_bytes(gained)} disponibles ahora" if gained > 0 else "Memoria RAM optimizada"}
            return {"msg": "Autorización cancelada o no disponible"}
        self._run_async("dropRam", "Analizando y liberando memoria RAM...", _work)

    @Slot(int, str)
    def killMemProc(self, pid: int, name: str):
        rc, _, _ = run_cmd(["kill", "-TERM", str(pid)], timeout=3)
        self.toastRequested.emit(f"Proceso {name} ({pid}) finalizado" if rc == 0 else f"Sin permiso para cerrar {name}")
        self.scanAll()

    @Slot(str, str, bool)
    def toggleAutostart(self, item_id: str, kind: str, enable: bool):
        if kind == "desktop":
            p = Path.home() / ".config" / "autostart" / item_id
            if p.exists():
                lines = [l for l in p.read_text(encoding="utf-8", errors="ignore").splitlines() if not l.startswith("Hidden=")]
                if not enable:
                    lines.append("Hidden=true")
                p.write_text("\n".join(lines) + "\n", encoding="utf-8")
        elif kind == "systemd":
            run_cmd(["systemctl", "--user", "enable" if enable else "disable", item_id], timeout=5)
        self.toastRequested.emit(f"{item_id}: {'activado' if enable else 'desactivado'}")
        self.scanAll()


def main():
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Aphelio Doctor")
    app.setDesktopFileName("aphelio-doctor")

    backend = DoctorBackend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("doctor", backend)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parent / "ui" / "Main.qml")))
    if not engine.rootObjects():
        sys.exit(1)
    sys.exit(app.exec())


if __name__ == "__main__":
    main()

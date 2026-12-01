#!/usr/bin/env python3
"""
Aphelio Calc — Hoja de Cálculo Profesional
Backend HTTP stdlib: importación/exportación XLSX y CSV real, persistencia de libros,
conector de datos API/URL y motor de scripts Python para automatización.
"""

import csv
import datetime
import io
import json
import math
import mimetypes
import os
from pathlib import Path
import re
import statistics
import subprocess
import threading
import time
import urllib.request
from urllib.parse import parse_qs, unquote, urlparse
import xml.etree.ElementTree as ET
import zipfile
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST = "127.0.0.1"
PORT = 8770
BASE_DIR = Path(__file__).resolve().parent
STATIC_DIR = BASE_DIR / "static"
DATA_DIR = Path.home() / ".local" / "share" / "aphelio-calc"
WORKBOOKS_DIR = DATA_DIR / "workbooks"
DATA_DIR.mkdir(parents=True, exist_ok=True)
WORKBOOKS_DIR.mkdir(parents=True, exist_ok=True)


# ---------------------------------------------------------------------------
# Coordinate & XLSX Helpers (Pure Stdlib)
# ---------------------------------------------------------------------------

def col_to_idx(col_str):
    res = 0
    for ch in col_str.upper():
        if "A" <= ch <= "Z":
            res = res * 26 + (ord(ch) - ord("A") + 1)
    return res - 1


def idx_to_col(idx):
    out = ""
    n = idx + 1
    while n > 0:
        n, rem = divmod(n - 1, 26)
        out = chr(65 + rem) + out
    return out


def split_ref(ref):
    m = re.fullmatch(r"([A-Za-z]+)(\d+)", str(ref).strip())
    if not m:
        return None
    return col_to_idx(m.group(1)), int(m.group(2)) - 1


def parse_xlsx_bytes(raw_bytes):
    """Parse an .xlsx file into Aphelio Calc workbook dict."""
    sheets = []
    with zipfile.ZipFile(io.BytesIO(raw_bytes), "r") as zf:
        names = set(zf.namelist())
        shared_strings = []
        if "xl/sharedStrings.xml" in names:
            ss_root = ET.fromstring(zf.read("xl/sharedStrings.xml"))
            ns = {"s": "http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
            for si in ss_root.findall("s:si", ns):
                parts = [t.text or "" for t in si.iter() if t.tag.endswith("}t") or t.tag == "t"]
                shared_strings.append("".join(parts))

        wb_xml = ET.fromstring(zf.read("xl/workbook.xml"))
        rel_map = {}
        if "xl/_rels/workbook.xml.rels" in names:
            rels_root = ET.fromstring(zf.read("xl/_rels/workbook.xml.rels"))
            for rel in rels_root:
                rid = rel.attrib.get("Id")
                target = rel.attrib.get("Target", "")
                if rid:
                    rel_map[rid] = target.lstrip("/")

        sheet_entries = []
        for elem in wb_xml.iter():
            if elem.tag.endswith("}sheet") or elem.tag == "sheet":
                sname = elem.attrib.get("name", f"Hoja{len(sheet_entries) + 1}")
                rid = None
                for ak, av in elem.attrib.items():
                    if ak.endswith("}id") or ak == "r:id":
                        rid = av
                        break
                target = rel_map.get(rid, f"worksheets/sheet{len(sheet_entries) + 1}.xml")
                if not target.startswith("xl/"):
                    target = f"xl/{target}"
                sheet_entries.append((sname, target))

        for sname, spath in sheet_entries:
            if spath not in names:
                continue
            s_root = ET.fromstring(zf.read(spath))
            cells = {}
            max_r, max_c = 100, 26
            for c_el in s_root.iter():
                if not (c_el.tag.endswith("}c") or c_el.tag == "c"):
                    continue
                ref = c_el.attrib.get("r", "")
                rc = split_ref(ref)
                if not rc:
                    continue
                c_idx, r_idx = rc
                max_r = max(max_r, r_idx + 10)
                max_c = max(max_c, c_idx + 4)

                ctype = c_el.attrib.get("t", "")
                f_el = None
                v_el = None
                is_el = None
                for child in c_el:
                    if child.tag.endswith("}f") or child.tag == "f":
                        f_el = child
                    elif child.tag.endswith("}v") or child.tag == "v":
                        v_el = child
                    elif child.tag.endswith("}is") or child.tag == "is":
                        is_el = child

                raw_val = ""
                if f_el is not None and f_el.text:
                    raw_val = "=" + f_el.text.lstrip("=")
                elif ctype == "s" and v_el is not None and v_el.text is not None:
                    idx = int(v_el.text)
                    raw_val = shared_strings[idx] if 0 <= idx < len(shared_strings) else ""
                elif ctype == "inlineStr" and is_el is not None:
                    raw_val = "".join(t.text or "" for t in is_el.iter() if t.tag.endswith("}t") or t.tag == "t")
                elif ctype == "b" and v_el is not None:
                    raw_val = "TRUE" if v_el.text == "1" else "FALSE"
                elif v_el is not None and v_el.text is not None:
                    raw_val = v_el.text

                if raw_val != "":
                    cells[ref.upper()] = {"raw": str(raw_val)}

            sheets.append({
                "id": f"sheet-{len(sheets) + 1}",
                "name": sname,
                "rows": max_r,
                "cols": max_c,
                "cells": cells,
                "colWidths": {},
                "freezeRow": 1,
                "condFormats": [],
            })

    if not sheets:
        sheets.append({
            "id": "sheet-1",
            "name": "Hoja1",
            "rows": 100,
            "cols": 26,
            "cells": {},
            "colWidths": {},
            "freezeRow": 0,
            "condFormats": [],
        })
    return {"name": "Libro importado", "sheets": sheets, "scripts": []}


def xml_escape(text):
    return (
        str(text)
        .replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


def build_xlsx_bytes(workbook):
    """Build a valid multi-sheet .xlsx file preserving formulas and values."""
    sheets = workbook.get("sheets", []) or [{"name": "Hoja1", "cells": {}}]
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zf:
        ct_overrides = [
            '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>',
            '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>',
        ]
        wb_sheets_xml = []
        wb_rels_xml = [
            '<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        ]

        for i, sheet in enumerate(sheets, start=1):
            sname = xml_escape(sheet.get("name", f"Hoja{i}")[:31])
            ct_overrides.append(
                f'<Override PartName="/xl/worksheets/sheet{i}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
            )
            wb_sheets_xml.append(f'<sheet name="{sname}" sheetId="{i}" r:id="rId{i}"/>')
            wb_rels_xml.append(
                f'<Relationship Id="rId{i}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet{i}.xml"/>'
            )

            # Group cells by row number
            rows_map = {}
            for ref, cell_obj in (sheet.get("cells") or {}).items():
                rc = split_ref(ref)
                if not rc:
                    continue
                c_idx, r_idx = rc
                raw = str(cell_obj.get("raw", "")) if isinstance(cell_obj, dict) else str(cell_obj or "")
                val = cell_obj.get("val", "") if isinstance(cell_obj, dict) else raw
                style = cell_obj.get("style", {}) if isinstance(cell_obj, dict) else {}
                if raw == "" and not style:
                    continue
                rows_map.setdefault(r_idx + 1, []).append((c_idx, ref.upper(), raw, val, style))

            row_xml_parts = []
            for r_num in sorted(rows_map.keys()):
                cells_in_row = sorted(rows_map[r_num], key=lambda x: x[0])
                c_xml = []
                for _, ref, raw, val, style in cells_in_row:
                    s_idx = 1 if isinstance(style, dict) and style.get("bold") else 0
                    if raw.startswith("="):
                        formula = xml_escape(raw[1:])
                        try:
                            num = float(val)
                            if math.isfinite(num):
                                c_xml.append(f'<c r="{ref}" s="{s_idx}"><f>{formula}</f><v>{num}</v></c>')
                            else:
                                c_xml.append(f'<c r="{ref}" s="{s_idx}" t="str"><f>{formula}</f><v>{xml_escape(val)}</v></c>')
                        except (TypeError, ValueError):
                            c_xml.append(f'<c r="{ref}" s="{s_idx}" t="str"><f>{formula}</f><v>{xml_escape(val)}</v></c>')
                    else:
                        try:
                            if raw != "" and not raw.startswith("0") or raw == "0" or "." in raw:
                                num = float(raw)
                                if math.isfinite(num):
                                    c_xml.append(f'<c r="{ref}" s="{s_idx}"><v>{num}</v></c>')
                                    continue
                        except ValueError:
                            pass
                        c_xml.append(f'<c r="{ref}" s="{s_idx}" t="inlineStr"><is><t>{xml_escape(raw)}</t></is></c>')
                row_xml_parts.append(f'<row r="{r_num}">{"".join(c_xml)}</row>')

            sheet_xml = (
                '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
                '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
                f'<sheetData>{"".join(row_xml_parts)}</sheetData>'
                '</worksheet>'
            )
            zf.writestr(f"xl/worksheets/sheet{i}.xml", sheet_xml.encode("utf-8"))

        content_types = (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            + "".join(ct_overrides)
            + "</Types>"
        )
        root_rels = (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
            '</Relationships>'
        )
        workbook_xml = (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
            f'<sheets>{"".join(wb_sheets_xml)}</sheets>'
            '</workbook>'
        )
        wb_rels = (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            + "".join(wb_rels_xml)
            + "</Relationships>"
        )
        styles_xml = (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<fonts count="2">'
            '<font><sz val="11"/><name val="Calibri"/></font>'
            '<font><b/><sz val="11"/><name val="Calibri"/></font>'
            '</fonts>'
            '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>'
            '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
            '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
            '<cellXfs count="2">'
            '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
            '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
            '</cellXfs>'
            '</styleSheet>'
        )

        zf.writestr("[Content_Types].xml", content_types.encode("utf-8"))
        zf.writestr("_rels/.rels", root_rels.encode("utf-8"))
        zf.writestr("xl/workbook.xml", workbook_xml.encode("utf-8"))
        zf.writestr("xl/_rels/workbook.xml.rels", wb_rels.encode("utf-8"))
        zf.writestr("xl/styles.xml", styles_xml.encode("utf-8"))

    return buf.getvalue()


# ---------------------------------------------------------------------------
# Python Script Automation Sandbox
# ---------------------------------------------------------------------------

def run_workbook_python_script(code, workbook, active_sheet_idx=0):
    """Execute user Python script against workbook cells and return updated sheets + logs."""
    sheets = workbook.get("sheets") or []
    if not sheets:
        return False, "No hay hojas en el libro", sheets, []

    logs = []
    cur_idx = max(0, min(len(sheets) - 1, int(active_sheet_idx)))

    def get_sheet(name_or_idx=None):
        if name_or_idx is None:
            return sheets[cur_idx]
        if isinstance(name_or_idx, int):
            return sheets[name_or_idx]
        for s in sheets:
            if s.get("name") == str(name_or_idx):
                return s
        raise KeyError(f"Hoja no encontrada: {name_or_idx}")

    def parse_val(v):
        if isinstance(v, (int, float)):
            return v
        s = str(v)
        try:
            if "." in s:
                return float(s)
            return int(s)
        except ValueError:
            return s

    def cell(ref, sheet=None):
        sh = get_sheet(sheet)
        c = (sh.get("cells") or {}).get(str(ref).upper(), {})
        raw = c.get("val", c.get("raw", "")) if isinstance(c, dict) else c
        return parse_val(raw)

    def raw_cell(ref, sheet=None):
        sh = get_sheet(sheet)
        c = (sh.get("cells") or {}).get(str(ref).upper(), {})
        return c.get("raw", "") if isinstance(c, dict) else str(c or "")

    def set_cell(ref, value, sheet=None, bold=None, bg=None, fg=None):
        sh = get_sheet(sheet)
        cells = sh.setdefault("cells", {})
        key = str(ref).upper()
        cur = cells.get(key)
        if not isinstance(cur, dict):
            cur = {"raw": ""}
        cur["raw"] = "" if value is None else str(value)
        if bold is not None or bg is not None or fg is not None:
            st = cur.setdefault("style", {})
            if bold is not None:
                st["bold"] = bool(bold)
            if bg is not None:
                st["bg"] = str(bg)
            if fg is not None:
                st["fg"] = str(fg)
        cells[key] = cur

    def range_values(rng, sheet=None):
        sh = get_sheet(sheet)
        parts = str(rng).upper().split(":")
        if len(parts) != 2:
            return [[cell(parts[0], sheet)]]
        p1, p2 = split_ref(parts[0]), split_ref(parts[1])
        if not p1 or not p2:
            return []
        c1, r1 = min(p1[0], p2[0]), min(p1[1], p2[1])
        c2, r2 = max(p1[0], p2[0]), max(p1[1], p2[1])
        out = []
        for r in range(r1, r2 + 1):
            row_vals = []
            for c in range(c1, c2 + 1):
                row_vals.append(cell(f"{idx_to_col(c)}{r + 1}", sh.get("name")))
            out.append(row_vals)
        return out

    def add_sheet(name):
        for s in sheets:
            if s.get("name") == name:
                return s
        ns = {
            "id": f"sheet-{int(time.time() * 1000)}",
            "name": str(name)[:31],
            "rows": 100,
            "cols": 26,
            "cells": {},
            "colWidths": {},
            "freezeRow": 0,
            "condFormats": [],
        }
        sheets.append(ns)
        return ns

    def log(*args):
        logs.append(" ".join(str(a) for a in args))

    safe_builtins = {
        "abs": abs, "all": all, "any": any, "bool": bool, "dict": dict,
        "enumerate": enumerate, "filter": filter, "float": float, "int": int,
        "len": len, "list": list, "map": map, "max": max, "min": min,
        "pow": pow, "print": log, "range": range, "round": round,
        "set": set, "sorted": sorted, "str": str, "sum": sum, "tuple": tuple,
        "zip": zip,
    }
    env = {
        "__builtins__": safe_builtins,
        "math": math,
        "statistics": statistics,
        "datetime": datetime,
        "json": json,
        "re": re,
        "cell": cell,
        "raw_cell": raw_cell,
        "set_cell": set_cell,
        "range_values": range_values,
        "add_sheet": add_sheet,
        "get_sheet": get_sheet,
        "sheets": sheets,
        "idx_to_col": idx_to_col,
        "col_to_idx": col_to_idx,
        "log": log,
    }

    try:
        exec(compile(str(code), "<aphelio_script>", "exec"), env, env)
        return True, "Script ejecutado correctamente", sheets, logs
    except Exception as exc:
        return False, f"{type(exc).__name__}: {exc}", sheets, logs


# ---------------------------------------------------------------------------
# URL / API Importer
# ---------------------------------------------------------------------------

def fetch_url_table(url):
    parsed = urlparse(url)
    if parsed.scheme not in ("http", "https"):
        return False, "Solo se permiten URLs http:// o https://", []
    req = urllib.request.Request(url, headers={"User-Agent": "AphelioCalc/1.0"})
    with urllib.request.urlopen(req, timeout=8) as resp:
        raw = resp.read(2 * 1024 * 1024).decode("utf-8", errors="replace")

    stripped = raw.lstrip()
    if stripped.startswith("[") or stripped.startswith("{"):
        data = json.loads(raw)
        if isinstance(data, dict):
            # Look for first list value inside dict (common API wrapper)
            list_val = next((v for v in data.values() if isinstance(v, list)), None)
            data = list_val if list_val is not None else [data]
        if not isinstance(data, list) or not data:
            return False, "El JSON no contiene filas tabulares", []
        if isinstance(data[0], dict):
            headers = []
            for row in data[:50]:
                for k in row.keys():
                    if k not in headers:
                        headers.append(k)
            rows = [headers]
            for item in data[:1000]:
                rows.append(["" if item.get(h) is None else str(item.get(h)) for h in headers])
            return True, f"Importadas {len(rows) - 1} filas JSON", rows
        return True, f"Importadas {len(data)} filas", [r if isinstance(r, list) else [str(r)] for r in data[:1000]]

    reader = csv.reader(io.StringIO(raw))
    rows = [r for _, r in zip(range(1000), reader)]
    return True, f"Importadas {len(rows)} filas CSV", rows


# ---------------------------------------------------------------------------
# HTTP Request Handler
# ---------------------------------------------------------------------------

class CalcHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, format, *args):
        return

    def send_json(self, data, status=HTTPStatus.OK):
        body = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def send_file(self, path: Path):
        if not path.is_file():
            self.send_error(HTTPStatus.NOT_FOUND, "Not found")
            return
        mime, _ = mimetypes.guess_type(str(path))
        data = path.read_bytes()
        self.send_response(HTTPStatus.OK)
        self.send_header("Content-Type", f"{mime or 'application/octet-stream'}; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def read_json_body(self):
        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0 or length > 20 * 1024 * 1024:
            return {}
        try:
            return json.loads(self.rfile.read(length).decode("utf-8"))
        except json.JSONDecodeError:
            return {}

    def do_GET(self):
        parsed = urlparse(self.path)
        path = unquote(parsed.path)

        if path == "/":
            self.send_file(STATIC_DIR / "index.html")
            return

        if path.startswith("/static/"):
            rel = path[len("/static/"):]
            cand = (STATIC_DIR / rel).resolve()
            if STATIC_DIR in cand.parents:
                self.send_file(cand)
            else:
                self.send_error(HTTPStatus.FORBIDDEN)
            return

        if path == "/api/workbooks":
            files = []
            for p in sorted(WORKBOOKS_DIR.glob("*.json"), key=lambda x: x.stat().st_mtime, reverse=True):
                files.append({
                    "name": p.stem,
                    "updated": int(p.stat().st_mtime),
                    "size": p.stat().st_size,
                })
            self.send_json({"workbooks": files})
            return

        if path == "/api/printers":
            printers = []
            default_printer = ""
            try:
                out = subprocess.check_output(["lpstat", "-p", "-d"], text=True, stderr=subprocess.STDOUT, timeout=3)
                for line in out.splitlines():
                    line = line.strip()
                    m_def = re.search(r"(?:system default destination|destino predeterminado del sistema):\s*(\S+)", line, re.I)
                    if m_def:
                        default_printer = m_def.group(1)
                        continue
                    m_pr = re.match(r"^(?:printer|la impresora)\s+(\S+)\s+(.+)$", line, re.I)
                    if m_pr:
                        pname = m_pr.group(1)
                        rest = m_pr.group(2).lower()
                        status = "Lista" if ("idle" in rest or "inactiva" in rest) else "Ocupada" if ("printing" in rest or "imprimiendo" in rest) else "Deshabilitada"
                        printers.append({"name": pname, "label": pname.replace("_", " "), "status": status})
            except Exception:
                pass
            for p in printers:
                p["is_default"] = (p["name"] == default_printer)
            self.send_json({"ok": True, "printers": printers, "default": default_printer})
            return

        if path == "/api/fs/list":
            qs = parse_qs(parsed.query)
            req_path = qs.get("path", [""])[0].strip()
            home = Path.home()
            if req_path:
                cur = Path(req_path).expanduser().resolve()
            else:
                cur = next((p for p in (home / "Documentos", home / "Documents", home) if p.is_dir()), home)
            if not cur.is_dir():
                cur = home
            places = []
            for label, cand in [
                ("Inicio", home),
                ("Escritorio", home / "Desktop"),
                ("Escritorio", home / "Escritorio"),
                ("Documentos", home / "Documents"),
                ("Documentos", home / "Documentos"),
                ("Descargas", home / "Downloads"),
                ("Descargas", home / "Descargas"),
                ("Libros Aphelio", WORKBOOKS_DIR),
            ]:
                if cand.is_dir() and not any(p["path"] == str(cand) or p["name"] == label for p in places):
                    places.append({"name": label, "path": str(cand)})
            entries = []
            try:
                for item in sorted(cur.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower())):
                    if item.name.startswith("."):
                        continue
                    try:
                        st = item.stat()
                        entries.append({
                            "name": item.name,
                            "is_dir": item.is_dir(),
                            "size": 0 if item.is_dir() else st.st_size,
                        })
                    except OSError:
                        continue
            except PermissionError:
                pass
            self.send_json({
                "ok": True,
                "path": str(cur),
                "parent": str(cur.parent) if cur.parent != cur else "",
                "places": places,
                "entries": entries[:300],
            })
            return

        if path.startswith("/api/workbooks/"):
            name = re.sub(r"[^a-zA-Z0-9._-]", "_", path.split("/api/workbooks/", 1)[1])
            target = WORKBOOKS_DIR / f"{name}.json"
            if not target.exists():
                self.send_json({"ok": False, "error": "Libro no encontrado"}, HTTPStatus.NOT_FOUND)
                return
            self.send_json({"ok": True, "workbook": json.loads(target.read_text(encoding="utf-8"))})
            return

        self.send_error(HTTPStatus.NOT_FOUND)

    def do_POST(self):
        parsed = urlparse(self.path)
        path = unquote(parsed.path)

        if path == "/api/import/xlsx":
            length = int(self.headers.get("Content-Length", "0"))
            if length <= 0 or length > 25 * 1024 * 1024:
                self.send_json({"ok": False, "error": "Archivo inválido"}, HTTPStatus.BAD_REQUEST)
                return
            raw = self.rfile.read(length)
            try:
                wb = parse_xlsx_bytes(raw)
                self.send_json({"ok": True, "workbook": wb})
            except Exception as exc:
                self.send_json({"ok": False, "error": str(exc)}, HTTPStatus.BAD_REQUEST)
            return

        body = self.read_json_body()

        if path == "/api/export/xlsx":
            try:
                xlsx_bytes = build_xlsx_bytes(body.get("workbook", {}))
                fname = re.sub(r"[^a-zA-Z0-9._-]", "_", str(body.get("filename", "libro"))) + ".xlsx"
                self.send_response(HTTPStatus.OK)
                self.send_header("Content-Type", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
                self.send_header("Content-Disposition", f'attachment; filename="{fname}"')
                self.send_header("Content-Length", str(len(xlsx_bytes)))
                self.end_headers()
                self.wfile.write(xlsx_bytes)
            except Exception as exc:
                self.send_json({"ok": False, "error": str(exc)}, HTTPStatus.INTERNAL_SERVER_ERROR)
            return

        if path == "/api/fs/mkdir":
            parent_dir = Path(str(body.get("path", "") or Path.home())).expanduser().resolve()
            folder_name = re.sub(r'[/\\\x00]', "_", str(body.get("name", "")).strip())
            if not folder_name:
                self.send_json({"ok": False, "error": "Nombre inválido"}, HTTPStatus.BAD_REQUEST)
                return
            target = parent_dir / folder_name
            try:
                target.mkdir(parents=True, exist_ok=True)
                self.send_json({"ok": True, "path": str(target)})
            except Exception as exc:
                self.send_json({"ok": False, "error": str(exc)}, HTTPStatus.BAD_REQUEST)
            return

        if path == "/api/fs/save":
            target_dir = Path(str(body.get("dir", "") or Path.home())).expanduser().resolve()
            raw_name = re.sub(r'[/\\\x00]', "_", str(body.get("filename", "Libro")).strip()) or "Libro"
            ext = str(body.get("ext", "xlsx")).lower().lstrip(".")
            if not raw_name.lower().endswith(f".{ext}"):
                raw_name = f"{raw_name}.{ext}"
            target = target_dir / raw_name
            try:
                target_dir.mkdir(parents=True, exist_ok=True)
                if ext == "xlsx":
                    target.write_bytes(build_xlsx_bytes(body.get("workbook", {})))
                else:
                    target.write_text(str(body.get("textContent", "")), encoding="utf-8")
                self.send_json({"ok": True, "savedPath": str(target), "filename": raw_name})
            except Exception as exc:
                self.send_json({"ok": False, "error": str(exc)}, HTTPStatus.INTERNAL_SERVER_ERROR)
            return

        if path == "/api/workbooks/save":
            wb = body.get("workbook", {})
            raw_name = str(wb.get("name") or "MiLibro").strip()
            safe_name = re.sub(r"[^a-zA-Z0-9._-]", "_", raw_name) or "MiLibro"
            target = WORKBOOKS_DIR / f"{safe_name}.json"
            target.write_text(json.dumps(wb, ensure_ascii=False), encoding="utf-8")
            self.send_json({"ok": True, "name": safe_name})
            return

        if path == "/api/script/run":
            ok, msg, sheets, logs = run_workbook_python_script(
                body.get("code", ""),
                body.get("workbook", {}),
                body.get("activeSheet", 0),
            )
            self.send_json({"ok": ok, "message": msg, "sheets": sheets, "logs": logs})
            return

        if path == "/api/import/url":
            try:
                ok, msg, rows = fetch_url_table(str(body.get("url", "")).strip())
                self.send_json({"ok": ok, "message": msg, "rows": rows})
            except Exception as exc:
                self.send_json({"ok": False, "message": str(exc), "rows": []})
            return

        self.send_error(HTTPStatus.NOT_FOUND)


def main():
    server = ThreadingHTTPServer((HOST, PORT), CalcHandler)
    print(f"Aphelio Calc serving on http://{HOST}:{PORT}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()

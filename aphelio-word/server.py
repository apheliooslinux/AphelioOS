#!/usr/bin/env python3
"""
Aphelio Word — Procesador de Textos Profesional
Backend HTTP stdlib: importación/exportación DOCX real, persistencia de documentos,
explorador de archivos local y detección de impresoras CUPS.
"""

from html.parser import HTMLParser
import io
import json
import mimetypes
from pathlib import Path
import re
import subprocess
from urllib.parse import parse_qs, unquote, urlparse
import xml.etree.ElementTree as ET
import zipfile
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST = "127.0.0.1"
PORT = 8771
BASE_DIR = Path(__file__).resolve().parent
STATIC_DIR = BASE_DIR / "static"
DATA_DIR = Path.home() / ".local" / "share" / "aphelio-word"
DOCS_DIR = DATA_DIR / "docs"
DATA_DIR.mkdir(parents=True, exist_ok=True)
DOCS_DIR.mkdir(parents=True, exist_ok=True)


def xml_escape(text):
    return (
        str(text)
        .replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


class HtmlToDocxBlocks(HTMLParser):
    """Extract structured paragraphs and inline formatting from HTML content."""

    def __init__(self):
        super().__init__()
        self.blocks = []
        self._cur_tag = "p"
        self._runs = []
        self._bold = False
        self._italic = False
        self._underline = False

    def _flush(self):
        text = "".join(r[0] for r in self._runs).strip()
        if text or self._runs:
            self.blocks.append((self._cur_tag, list(self._runs)))
        self._runs = []

    def handle_starttag(self, tag, attrs):
        t = tag.lower()
        if t in ("h1", "h2", "h3", "p", "li", "blockquote", "div"):
            if self._runs:
                self._flush()
            self._cur_tag = t
        elif t in ("b", "strong"):
            self._bold = True
        elif t in ("i", "em"):
            self._italic = True
        elif t == "u":
            self._underline = True
        elif t == "br":
            self._runs.append(("\n", self._bold, self._italic, self._underline))

    def handle_endtag(self, tag):
        t = tag.lower()
        if t in ("h1", "h2", "h3", "p", "li", "blockquote", "div"):
            self._flush()
            self._cur_tag = "p"
        elif t in ("b", "strong"):
            self._bold = False
        elif t in ("i", "em"):
            self._italic = False
        elif t == "u":
            self._underline = False

    def handle_data(self, data):
        if data:
            self._runs.append((data, self._bold, self._italic, self._underline))


def build_docx_bytes(html_content, title="Documento"):
    """Build a valid .docx archive from editor HTML."""
    parser = HtmlToDocxBlocks()
    parser.feed(html_content or "<p></p>")
    if parser._runs:
        parser._flush()
    blocks = parser.blocks or [("p", [(title, False, False, False)])]

    p_xml_list = []
    for tag, runs in blocks:
        p_pr = ""
        if tag == "h1":
            p_pr = '<w:pPr><w:pStyle w:val="Heading1"/></w:pPr>'
        elif tag == "h2":
            p_pr = '<w:pPr><w:pStyle w:val="Heading2"/></w:pPr>'
        elif tag == "h3":
            p_pr = '<w:pPr><w:pStyle w:val="Heading3"/></w:pPr>'
        elif tag == "li":
            runs = [("• ", True, False, False)] + runs

        r_xml = []
        for text, b, i, u in runs:
            rpr_parts = []
            if b or tag in ("h1", "h2", "h3"):
                rpr_parts.append("<w:b/>")
            if i or tag == "blockquote":
                rpr_parts.append("<w:i/>")
            if u:
                rpr_parts.append('<w:u w:val="single"/>')
            if tag == "h1":
                rpr_parts.append('<w:sz w:val="36"/>')
            elif tag == "h2":
                rpr_parts.append('<w:sz w:val="28"/>')
            elif tag == "h3":
                rpr_parts.append('<w:sz w:val="24"/>')
            rpr = f"<w:rPr>{''.join(rpr_parts)}</w:rPr>" if rpr_parts else ""
            r_xml.append(f'<w:r>{rpr}<w:t xml:space="preserve">{xml_escape(text)}</w:t></w:r>')
        p_xml_list.append(f"<w:p>{p_pr}{''.join(r_xml)}</w:p>")

    document_xml = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        f'<w:body>{"".join(p_xml_list)}<w:sectPr/></w:body></w:document>'
    )
    content_types = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '</Types>'
    )
    rels = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '</Relationships>'
    )

    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("[Content_Types].xml", content_types)
        zf.writestr("_rels/.rels", rels)
        zf.writestr("word/document.xml", document_xml)
    return buf.getvalue()


def parse_docx_bytes(raw_bytes):
    """Parse a .docx file into clean HTML for the editor."""
    with zipfile.ZipFile(io.BytesIO(raw_bytes), "r") as zf:
        if "word/document.xml" not in zf.namelist():
            return "<p>Documento vacío</p>"
        root = ET.fromstring(zf.read("word/document.xml"))
    html_parts = []
    for p in root.iter():
        if not (p.tag.endswith("}p") or p.tag == "p"):
            continue
        style = ""
        for pstyle in p.iter():
            if pstyle.tag.endswith("}pStyle"):
                for k, v in pstyle.attrib.items():
                    if k.endswith("}val") or k == "val":
                        style = v
        texts = []
        for t in p.iter():
            if (t.tag.endswith("}t") or t.tag == "t") and t.text:
                texts.append(xml_escape(t.text))
        line = "".join(texts).strip()
        if not line:
            html_parts.append("<p><br></p>")
        elif "Heading1" in style or "Title" in style:
            html_parts.append(f"<h1>{line}</h1>")
        elif "Heading2" in style:
            html_parts.append(f"<h2>{line}</h2>")
        elif "Heading3" in style:
            html_parts.append(f"<h3>{line}</h3>")
        else:
            html_parts.append(f"<p>{line}</p>")
    return "".join(html_parts) or "<p></p>"


class WordHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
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
            self.send_error(HTTPStatus.NOT_FOUND)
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
            cand = (STATIC_DIR / path[len("/static/"):]).resolve()
            if STATIC_DIR in cand.parents:
                self.send_file(cand)
            else:
                self.send_error(HTTPStatus.FORBIDDEN)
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
                        printers.append({"name": pname, "label": pname.replace("_", " "), "status": status, "is_default": pname == default_printer})
            except Exception:
                pass
            self.send_json({"ok": True, "printers": printers, "default": default_printer})
            return

        if path == "/api/fs/list":
            qs = parse_qs(parsed.query)
            req_path = qs.get("path", [""])[0].strip()
            home = Path.home()
            cur = Path(req_path).expanduser().resolve() if req_path else next((p for p in (home / "Documentos", home / "Documents", home) if p.is_dir()), home)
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
                ("Docs Aphelio", DOCS_DIR),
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
                        entries.append({"name": item.name, "is_dir": item.is_dir(), "size": 0 if item.is_dir() else st.st_size})
                    except OSError:
                        continue
            except PermissionError:
                pass
            self.send_json({"ok": True, "path": str(cur), "parent": str(cur.parent) if cur.parent != cur else "", "places": places, "entries": entries[:300]})
            return

        if path == "/api/docs":
            docs = []
            for p in sorted(DOCS_DIR.glob("*.json"), key=lambda x: x.stat().st_mtime, reverse=True):
                docs.append({"name": p.stem, "updated": int(p.stat().st_mtime), "size": p.stat().st_size})
            self.send_json({"docs": docs})
            return

        if path.startswith("/api/docs/"):
            name = re.sub(r"[^a-zA-Z0-9._-]", "_", path.split("/api/docs/", 1)[1])
            target = DOCS_DIR / f"{name}.json"
            if not target.exists():
                self.send_json({"ok": False, "error": "Documento no encontrado"}, HTTPStatus.NOT_FOUND)
                return
            self.send_json({"ok": True, "doc": json.loads(target.read_text(encoding="utf-8"))})
            return

        self.send_error(HTTPStatus.NOT_FOUND)

    def do_POST(self):
        parsed = urlparse(self.path)
        path = unquote(parsed.path)

        if path == "/api/import/docx":
            length = int(self.headers.get("Content-Length", "0"))
            if length <= 0 or length > 25 * 1024 * 1024:
                self.send_json({"ok": False, "error": "Archivo inválido"}, HTTPStatus.BAD_REQUEST)
                return
            raw = self.rfile.read(length)
            try:
                html = parse_docx_bytes(raw)
                self.send_json({"ok": True, "html": html})
            except Exception as exc:
                self.send_json({"ok": False, "error": str(exc)}, HTTPStatus.BAD_REQUEST)
            return

        body = self.read_json_body()

        if path == "/api/export/docx":
            data = build_docx_bytes(body.get("html", ""), body.get("title", "Documento"))
            fname = re.sub(r"[^a-zA-Z0-9._-]", "_", str(body.get("title", "Documento"))) + ".docx"
            self.send_response(HTTPStatus.OK)
            self.send_header("Content-Type", "application/vnd.openxmlformats-officedocument.wordprocessingml.document")
            self.send_header("Content-Disposition", f'attachment; filename="{fname}"')
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
            return

        if path == "/api/docs/save":
            doc = body.get("doc", {})
            raw_name = str(doc.get("name") or "Documento").strip()
            safe_name = re.sub(r"[^a-zA-Z0-9._-]", "_", raw_name) or "Documento"
            (DOCS_DIR / f"{safe_name}.json").write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
            self.send_json({"ok": True, "name": safe_name})
            return

        if path == "/api/fs/mkdir":
            parent_dir = Path(str(body.get("path", "") or Path.home())).expanduser().resolve()
            folder_name = re.sub(r'[/\\\x00]', "_", str(body.get("name", "")).strip())
            if not folder_name:
                self.send_json({"ok": False, "error": "Nombre inválido"}, HTTPStatus.BAD_REQUEST)
                return
            target = parent_dir / folder_name
            target.mkdir(parents=True, exist_ok=True)
            self.send_json({"ok": True, "path": str(target)})
            return

        if path == "/api/fs/save":
            target_dir = Path(str(body.get("dir", "") or Path.home())).expanduser().resolve()
            raw_name = re.sub(r'[/\\\x00]', "_", str(body.get("filename", "Documento")).strip()) or "Documento"
            ext = str(body.get("ext", "docx")).lower().lstrip(".")
            if not raw_name.lower().endswith(f".{ext}"):
                raw_name = f"{raw_name}.{ext}"
            target = target_dir / raw_name
            target_dir.mkdir(parents=True, exist_ok=True)
            if ext == "docx":
                target.write_bytes(build_docx_bytes(body.get("html", ""), raw_name))
            else:
                target.write_text(str(body.get("textContent", "")), encoding="utf-8")
            self.send_json({"ok": True, "savedPath": str(target), "filename": raw_name})
            return

        self.send_error(HTTPStatus.NOT_FOUND)


def main():
    server = ThreadingHTTPServer((HOST, PORT), WordHandler)
    print(f"Aphelio Word serving on http://{HOST}:{PORT}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()

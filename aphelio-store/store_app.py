#!/usr/bin/env python3
import os
import subprocess
import sys
import time
import urllib.request

from PySide6.QtCore import QUrl, Qt
from PySide6.QtGui import QIcon
from PySide6.QtWebEngineWidgets import QWebEngineView
from PySide6.QtWidgets import QApplication, QMainWindow

APP_DIR = "/usr/share/aphelio-store"
URL = "http://127.0.0.1:8767"


def ensure_backend():
    try:
        urllib.request.urlopen(f"{URL}/api/catalog", timeout=0.4)
        return None
    except Exception:
        pass
    proc = subprocess.Popen(
        [sys.executable, os.path.join(APP_DIR, "store_server.py")],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    for _ in range(30):
        try:
            urllib.request.urlopen(f"{URL}/api/catalog", timeout=0.3)
            break
        except Exception:
            time.sleep(0.15)
    return proc


def main():
    os.environ.setdefault("QT_QPA_PLATFORM", "wayland")
    os.environ.setdefault("QTWEBENGINE_DISABLE_SANDBOX", "1")
    os.environ.setdefault("QTWEBENGINE_CHROMIUM_FLAGS", "--no-sandbox --disable-gpu-compositing")
    backend = ensure_backend()

    app = QApplication(sys.argv)
    app.setApplicationName("Aphelio Store")
    app.setDesktopFileName("aphelio-store")

    icon_path = "/usr/share/icons/hicolor/scalable/apps/aphelio-store.svg"
    if os.path.exists(icon_path):
        app.setWindowIcon(QIcon(icon_path))

    win = QMainWindow()
    win.setWindowTitle("Aphelio Store")
    win.resize(1180, 760)

    view = QWebEngineView(win)
    view.setContextMenuPolicy(Qt.NoContextMenu)
    view.load(QUrl(URL))
    win.setCentralWidget(view)
    win.show()

    rc = app.exec()
    if backend is not None:
        backend.terminate()
    sys.exit(rc)


if __name__ == "__main__":
    main()

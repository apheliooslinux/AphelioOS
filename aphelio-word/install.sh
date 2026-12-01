#!/bin/bash
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${HOME}/.local/share/aphelio-word"
BIN_DIR="${HOME}/.local/bin"
ICON_DIR="${HOME}/.local/share/icons/hicolor/scalable/apps"
APP_DIR="${HOME}/.local/share/applications"
SYSTEMD_DIR="${HOME}/.config/systemd/user"

mkdir -p "${INSTALL_DIR}/static" "${INSTALL_DIR}/assets" "${BIN_DIR}" "${ICON_DIR}" "${APP_DIR}" "${SYSTEMD_DIR}"

install -m 755 "${SRC_DIR}/server.py" "${INSTALL_DIR}/server.py"
install -m 755 "${SRC_DIR}/launch.sh" "${INSTALL_DIR}/launch.sh"
install -m 644 "${SRC_DIR}/static/index.html" "${INSTALL_DIR}/static/index.html"
install -m 644 "${SRC_DIR}/static/styles.css" "${INSTALL_DIR}/static/styles.css"
install -m 644 "${SRC_DIR}/static/app.js" "${INSTALL_DIR}/static/app.js"
install -m 644 "${SRC_DIR}/assets/aphelio-word.svg" "${INSTALL_DIR}/assets/aphelio-word.svg"
install -m 644 "${SRC_DIR}/assets/aphelio-word.svg" "${ICON_DIR}/aphelio-word.svg"

ln -sf "${INSTALL_DIR}/launch.sh" "${BIN_DIR}/aphelio-word"

cat > "${APP_DIR}/aphelio-word.desktop" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Aphelio Word
GenericName=Procesador de Textos Pro
Comment=Procesador de textos moderno compatible con DOCX, plantillas, impresión y edición visual
Exec=${BIN_DIR}/aphelio-word
Icon=aphelio-word
Terminal=false
Categories=Office;WordProcessor;
Keywords=Word;Document;DOCX;Text;Editor;Office;
StartupWMClass=AphelioWord
EOF

cat > "${SYSTEMD_DIR}/aphelio-word.service" <<EOF
[Unit]
Description=Aphelio Word (Servidor Procesador de Textos)
After=graphical-session.target

[Service]
Type=simple
ExecStart=/usr/bin/python3 ${INSTALL_DIR}/server.py
WorkingDirectory=${INSTALL_DIR}
Restart=on-failure
RestartSec=2

[Install]
WantedBy=default.target
EOF

systemctl --user daemon-reload
systemctl --user enable --now aphelio-word.service
systemctl --user restart aphelio-word.service

command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "${APP_DIR}" || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true

echo "Aphelio Word instalado y activo."

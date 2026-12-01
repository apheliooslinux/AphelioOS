#!/bin/bash
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${HOME}/.local/share/aphelio-calc"
BIN_DIR="${HOME}/.local/bin"
ICON_DIR="${HOME}/.local/share/icons/hicolor/scalable/apps"
APP_DIR="${HOME}/.local/share/applications"
SYSTEMD_DIR="${HOME}/.config/systemd/user"

mkdir -p "${INSTALL_DIR}/static" "${INSTALL_DIR}/assets" "${BIN_DIR}" "${ICON_DIR}" "${APP_DIR}" "${SYSTEMD_DIR}"

install -m 755 "${SRC_DIR}/server.py" "${INSTALL_DIR}/server.py"
install -m 755 "${SRC_DIR}/launch.sh" "${INSTALL_DIR}/launch.sh"
install -m 644 "${SRC_DIR}/static/index.html" "${INSTALL_DIR}/static/index.html"
install -m 644 "${SRC_DIR}/static/styles.css" "${INSTALL_DIR}/static/styles.css"
install -m 644 "${SRC_DIR}/static/engine.js" "${INSTALL_DIR}/static/engine.js"
install -m 644 "${SRC_DIR}/static/app.js" "${INSTALL_DIR}/static/app.js"
install -m 644 "${SRC_DIR}/assets/aphelio-calc.svg" "${INSTALL_DIR}/assets/aphelio-calc.svg"
install -m 644 "${SRC_DIR}/assets/aphelio-calc.svg" "${ICON_DIR}/aphelio-calc.svg"

ln -sf "${INSTALL_DIR}/launch.sh" "${BIN_DIR}/aphelio-calc"

cat > "${APP_DIR}/aphelio-calc.desktop" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Aphelio Calc
GenericName=Hoja de Cálculo Pro
Comment=Hoja de cálculo con fórmulas bilingües, gráficos, tablas dinámicas, XLSX y Python Studio
Exec=${BIN_DIR}/aphelio-calc
Icon=aphelio-calc
Terminal=false
Categories=Office;Spreadsheet;
Keywords=Excel;Calc;Spreadsheet;XLSX;Python;Formulas;
StartupWMClass=AphelioCalc
EOF

cat > "${SYSTEMD_DIR}/aphelio-calc.service" <<EOF
[Unit]
Description=Aphelio Calc (Servidor Hoja de Cálculo)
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
systemctl --user enable --now aphelio-calc.service
systemctl --user restart aphelio-calc.service

command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "${APP_DIR}" || true
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true

echo "Aphelio Calc instalado y activo."

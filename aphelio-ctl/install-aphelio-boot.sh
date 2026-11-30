#!/usr/bin/env bash
set -euo pipefail

# Instala el tema Plymouth de Aphelio OS y sincroniza AphelioEmblem.qml + LockScreen.qml en el sistema
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ $EUID -ne 0 ]]; then
    echo "Ejecuta como root: sudo $0" >&2
    exit 1
fi

echo "[Aphelio Boot] Instalando tema Plymouth en /usr/share/plymouth/themes/aphelio/..."
mkdir -p /usr/share/plymouth/themes/aphelio /etc/plymouth
cp -af "$ROOT_DIR/plymouth-theme/." /usr/share/plymouth/themes/aphelio/
cp -f "$ROOT_DIR/plymouth-theme/plymouthd.conf" /etc/plymouth/plymouthd.conf

if command -v plymouth-set-default-theme >/dev/null 2>&1; then
    plymouth-set-default-theme -R aphelio || true
fi

echo "[Aphelio Boot] Instalando AphelioEmblem.qml y LockScreen.qml en /etc/xdg/quickshell/aphelio/..."
mkdir -p /etc/xdg/quickshell/aphelio/components /etc/xdg/quickshell/aphelio/modules
install -Dm644 "$ROOT_DIR/quickshell/aphelio/components/AphelioEmblem.qml" /etc/xdg/quickshell/aphelio/components/AphelioEmblem.qml
install -Dm644 "$ROOT_DIR/quickshell/aphelio/modules/LockScreen.qml"      /etc/xdg/quickshell/aphelio/modules/LockScreen.qml

echo "[Aphelio Boot] Listo."

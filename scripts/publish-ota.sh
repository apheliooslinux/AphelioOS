#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="$ROOT_DIR/pkg/aphelio-core"
OTA_DIR="$ROOT_DIR/docs/repo"

if [[ $EUID -eq 0 ]]; then
    echo "ERROR: No ejecutes publish-ota.sh como root."
    exit 1
fi

mkdir -p "$OTA_DIR"
rm -f "$OTA_DIR"/aphelio-core-*.pkg.tar.*

cd "$PKG_DIR"
rm -rf src pkg
PKGDEST="$OTA_DIR" makepkg -f --noconfirm --clean

shopt -s nullglob
pkgs=("$OTA_DIR"/aphelio-core-*.pkg.tar.*)
repo-add "$OTA_DIR/aphelio.db.tar.gz" "${pkgs[@]}"
rm -f "$OTA_DIR/aphelio.db" "$OTA_DIR/aphelio.files"
cp -f "$OTA_DIR/aphelio.db.tar.gz" "$OTA_DIR/aphelio.db"
cp -f "$OTA_DIR/aphelio.files.tar.gz" "$OTA_DIR/aphelio.files"

echo ""
echo "¡Paquete OTA generado en $OTA_DIR!"
ls -lh "$OTA_DIR"

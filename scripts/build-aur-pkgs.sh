#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$ROOT_DIR/repo"
AUR_WORK="$ROOT_DIR/repo/.aur-work"

if [[ $EUID -eq 0 ]]; then
    echo "ERROR: No ejecutes build-aur-pkgs.sh como root."
    exit 1
fi

mkdir -p "$REPO_DIR" "$AUR_WORK"

PKGS=("$@")
if [[ ${#PKGS[@]} -eq 0 ]]; then
    PKGS=(zen-browser-bin noctalia-shell)
fi

for pkg in "${PKGS[@]}"; do
    echo "[Aphelio AUR] Empaquetando $pkg desde AUR oficial..."
    rm -rf "${AUR_WORK:?}/$pkg"
    git clone --depth 1 "https://aur.archlinux.org/${pkg}.git" "$AUR_WORK/$pkg"
    (
        cd "$AUR_WORK/$pkg"
        if [[ "$pkg" == "noctalia-shell" ]]; then
            sed -i "s/'noctalia-qs'/'quickshell'/" PKGBUILD
            PKGDEST="$REPO_DIR" makepkg -d --noconfirm --clean
        else
            PKGDEST="$REPO_DIR" makepkg -s --noconfirm --needed --clean
        fi
    )
done

shopt -s nullglob
pkgs=("$REPO_DIR"/*.pkg.tar.*)
repo-add "$REPO_DIR/aphelio-local.db.tar.gz" "${pkgs[@]}"
echo "¡Paquetes AUR listos en $REPO_DIR!"

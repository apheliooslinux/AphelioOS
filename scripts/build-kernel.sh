#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KERNEL_DIR="$ROOT_DIR/kernel/linux-aphelio"
REPO_DIR="$ROOT_DIR/repo"

TARGET="${1:-all}" # lite | pro | all

if [[ $EUID -eq 0 ]]; then
    echo "ERROR: No ejecutes build-kernel.sh como root; makepkg debe correr como tu usuario normal."
    exit 1
fi

build_one() {
    local ed="$1"
    echo "============================================================"
    if [[ "$ed" == "pro" ]]; then
        echo " Aphelio OS Kernel [PRO] -> linux-aphelio-pro"
        echo " CPU: x86-64-v3 (AVX2/FMA/BMI2) | Clang ThinLTO -O3"
        echo " Sched: BORE + PREEMPT fijo + 1000 Hz + THP always"
    else
        echo " Aphelio OS Kernel [LITE] -> linux-aphelio"
        echo " CPU: x86_64 Universal (v1) | Clang ThinLTO -O3"
        echo " Sched: BORE + PREEMPT fijo + 1000 Hz + THP madvise + MGLRU"
    fi
    echo "============================================================"

    cd "$KERNEL_DIR"
    rm -rf src pkg
    APHELIO_EDITION="$ed" PKGDEST="$REPO_DIR" makepkg -s --noconfirm --needed --clean
}

mkdir -p "$REPO_DIR"
case "$TARGET" in
    lite|pro)
        build_one "$TARGET"
        ;;
    all)
        build_one lite
        build_one pro
        ;;
    *)
        echo "Uso: $0 [lite|pro|all]" >&2
        exit 1
        ;;
esac

shopt -s nullglob
pkgs=("$REPO_DIR"/linux-aphelio-*.pkg.tar.*)
if [[ ${#pkgs[@]} -eq 0 ]]; then
    echo "ERROR: No se generaron paquetes linux-aphelio en $REPO_DIR"
    exit 1
fi

echo "[Aphelio Kernel] Actualizando repositorio local en $REPO_DIR/aphelio-local.db.tar.gz..."
repo-add "$REPO_DIR/aphelio-local.db.tar.gz" "${pkgs[@]}"

echo ""
echo "¡Kernels listos en $REPO_DIR!"
ls -lh "$REPO_DIR"/linux-aphelio-*.pkg.tar.*
echo ""
echo "Construye tus ISOs con tu kernel propio:"
echo "  sudo ./scripts/build-iso.sh lite"
echo "  sudo ./scripts/build-iso.sh pro"

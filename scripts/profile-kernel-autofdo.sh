#!/usr/bin/env bash
set -euo pipefail

# Aphelio OS — Generador de perfil AutoFDO real para superar a CachyOS en CPU
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="$ROOT_DIR/kernel/linux-aphelio"
PERF_DATA="/tmp/aphelio-autofdo.perf.data"
AFDO_PROF="$OUT_DIR/aphelio-autofdo.afdo"

for cmd in perf llvm-profgen; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "Falta '$cmd'. Instala: sudo pacman -S --needed perf llvm" >&2
        exit 1
    fi
done

VMLINUX="/usr/lib/modules/$(uname -r)/build/vmlinux"
if [[ ! -f "$VMLINUX" ]]; then
    echo "No se encontró $VMLINUX. Instala linux-aphelio-pro-headers (o linux-aphelio-headers) y arranca con ese kernel." >&2
    exit 1
fi

echo "[Aphelio AutoFDO] Grabando 60s de actividad real (abre navegador, juegos, editor, compila algo)..."
sudo perf record -e br_inst_retired.near_taken:pp -a -N -b -c 500009 -o "$PERF_DATA" -- sleep 60

echo "[Aphelio AutoFDO] Convirtiendo perfil a formato LLVM AutoFDO..."
llvm-profgen --kernel --binary="$VMLINUX" --perfdata="$PERF_DATA" --output="$AFDO_PROF"
rm -f "$PERF_DATA"

echo ""
echo "¡Perfil AutoFDO generado en $AFDO_PROF!"
echo "Recompila el kernel Pro con AutoFDO ejecutando:"
echo "  APHELIO_AUTOFDO=yes APHELIO_AUTOFDO_PROFILE='$AFDO_PROF' ./scripts/build-kernel.sh pro"

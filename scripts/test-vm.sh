#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VM_DIR="$ROOT_DIR/vm"
DISK_IMG="$VM_DIR/aphelio-disk.qcow2"
OVMF_CODE="/usr/share/edk2/x64/OVMF_CODE.4m.fd"
OVMF_VARS_SRC="/usr/share/edk2/x64/OVMF_VARS.4m.fd"
OVMF_VARS="$VM_DIR/OVMF_VARS_SDL.4m.fd"

mkdir -p "$VM_DIR"

if [[ ! -f "$OVMF_CODE" ]]; then
    OVMF_CODE="/usr/share/edk2-ovmf/x64/OVMF_CODE.4m.fd"
    OVMF_VARS_SRC="/usr/share/edk2-ovmf/x64/OVMF_VARS.4m.fd"
fi
if [[ ! -f "$OVMF_VARS" && -f "$OVMF_VARS_SRC" ]]; then
    cp -f "$OVMF_VARS_SRC" "$OVMF_VARS"
fi
if [[ ! -f "$DISK_IMG" ]]; then
    qemu-img create -f qcow2 "$DISK_IMG" 40G
fi

MODE="${1:-iso}"
EXTRA_ARGS=()
DISK_IDX="2"
if [[ "$MODE" != "--disk" ]]; then
    ISO_PATH="$(ls -t "$ROOT_DIR/out/"*.iso 2>/dev/null | head -n 1 || true)"
    if [[ -z "$ISO_PATH" ]]; then
        echo "Error: no hay ninguna ISO en $ROOT_DIR/out/. Ejecuta primero: sudo ./scripts/build-iso.sh" >&2
        exit 1
    fi
    EXTRA_ARGS+=(-drive "file=$ISO_PATH,media=cdrom,readonly=on,if=none,id=cd0" -device "ide-cd,drive=cd0,bootindex=1")
    DISK_IDX="2"
else
    DISK_IDX="1"
fi

KVM_ARGS=()
if [[ -r /dev/kvm && -w /dev/kvm ]]; then
    KVM_ARGS=(-enable-kvm -cpu host)
else
    KVM_ARGS=(-cpu max)
fi

AUDIO_ARGS=()
if [[ -S "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/pipewire-0" ]]; then
    AUDIO_ARGS=(-audiodev pipewire,id=snd0 -device ich9-intel-hda -device hda-duplex,audiodev=snd0)
else
    AUDIO_ARGS=(-audiodev none,id=snd0 -device ich9-intel-hda -device hda-duplex,audiodev=snd0)
fi

exec qemu-system-x86_64 \
    "${KVM_ARGS[@]}" \
    "${AUDIO_ARGS[@]}" \
    -m 8192 \
    -smp 4 \
    -machine q35 \
    -drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" \
    -drive if=pflash,format=raw,file="$OVMF_VARS" \
    -drive "file=$DISK_IMG,if=none,id=hd0,format=qcow2" \
    -device "virtio-blk-pci,drive=hd0,bootindex=$DISK_IDX" \
    -device virtio-vga,xres=1920,yres=1080 -display gtk,zoom-to-fit=on \
    -device virtio-net-pci,netdev=net0 \
    -netdev user,id=net0,hostfwd=tcp:127.0.0.1:2222-:22 \
    -device qemu-xhci -device virtio-tablet-pci \
    "${EXTRA_ARGS[@]}"

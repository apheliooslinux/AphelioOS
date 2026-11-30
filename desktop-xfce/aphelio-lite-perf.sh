#!/usr/bin/env bash
# Aphelio OS Lite — Auto-detección de aceleración de video (VA-API) y renderizado ligero

export MOZ_DISABLE_RDD_SANDBOX=1
export MOZ_X11_EGL=1

# Detectar Intel Gen8+ (HD 500/600/UHD -> iHD) vs Intel antiguo (GM45/HD3000/4000 -> i965 + cairo)
if grep -qiE "GM45|G45|965GM|945GM|Sandy|Ivy" /sys/class/drm/card*/device/uevent 2>/dev/null; then
    export LIBVA_DRIVER_NAME=i965
    export GSK_RENDERER=cairo
    export LIBGL_DRI3_DISABLE=1
elif [[ -f /usr/lib/dri/iHD_drv_video.so ]] && lspci 2>/dev/null | grep -qi "Intel"; then
    export LIBVA_DRIVER_NAME=iHD
fi

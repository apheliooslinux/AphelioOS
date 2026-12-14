#!/usr/bin/env bash
set -euo pipefail

EDITION="${1:-pro}"
if [[ "$EDITION" != "pro" && "$EDITION" != "lite" ]]; then
    echo "Uso: sudo $0 [pro|lite]"
    echo "  pro  : Aphelio OS Wayland (Quickshell + Labwc + x86-64-v3, por defecto)"
    echo "  lite : Aphelio OS Lite (XFCE 4 + x86_64 universal para portátiles antiguos)"
    exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$ROOT_DIR/work"
PROFILE_DIR="$WORK_DIR/profile"
OUT_DIR="$ROOT_DIR/out"

if [[ $EUID -ne 0 ]]; then
    echo "Error: ejecuta este script como root (sudo ./scripts/build-iso.sh $EDITION)" >&2
    exit 1
fi

for cmd in mkarchiso mksquashfs xorriso; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "Error: falta '$cmd'. Instala archiso: sudo pacman -S --needed archiso" >&2
        exit 1
    fi
done

echo "[Aphelio OS ${EDITION^^}] Preparando perfil archiso en $PROFILE_DIR..."
rm -rf "$WORK_DIR"
mkdir -p "$PROFILE_DIR" "$OUT_DIR"
cp -a "$ROOT_DIR/archiso/." "$PROFILE_DIR/"

if [[ "$EDITION" == "lite" ]]; then
    cp -f "$ROOT_DIR/archiso/pacman-lite.conf" "$PROFILE_DIR/pacman.conf"
    cp -f "$ROOT_DIR/archiso/packages-lite.x86_64" "$PROFILE_DIR/packages.x86_64"
    cp -f "$ROOT_DIR/archiso/profiledef-lite.sh" "$PROFILE_DIR/profiledef.sh"
fi
rm -f "$PROFILE_DIR/pacman-lite.conf" "$PROFILE_DIR/packages-lite.x86_64" "$PROFILE_DIR/profiledef-lite.sh"

# Si existe el kernel propio compilado en repo/, usarlo automáticamente (pro -> linux-aphelio-pro, lite -> linux-aphelio)
if [[ -f "$ROOT_DIR/repo/aphelio-local.db.tar.gz" ]]; then
    APHELIO_KERN=""
    if [[ "$EDITION" == "pro" ]] && compgen -G "$ROOT_DIR/repo/linux-aphelio-pro-[0-9]*.pkg.tar.*" >/dev/null; then
        APHELIO_KERN="linux-aphelio-pro"
    elif compgen -G "$ROOT_DIR/repo/linux-aphelio-[0-9]*.pkg.tar.*" >/dev/null; then
        APHELIO_KERN="linux-aphelio"
    fi
    if [[ -n "$APHELIO_KERN" ]]; then
        echo "[Aphelio OS ${EDITION^^}] Detectado kernel propio ${APHELIO_KERN} en repo/ — activando..."
        python3 - "$PROFILE_DIR/pacman.conf" "$ROOT_DIR/repo" <<'PY'
import sys
from pathlib import Path
p = Path(sys.argv[1])
repo = sys.argv[2]
txt = p.read_text(encoding="utf-8")
block = f"[aphelio-local]\nSigLevel = Optional TrustAll\nServer = file://{repo}\n\n"
if "[aphelio-local]" not in txt:
    txt = txt.replace("[core]", block + "[core]", 1)
    p.write_text(txt, encoding="utf-8")
PY
        sed -i "s/^linux-cachyos-headers$/${APHELIO_KERN}-headers/; s/^linux-cachyos$/${APHELIO_KERN}/" "$PROFILE_DIR/packages.x86_64"
        find "$PROFILE_DIR/efiboot" "$PROFILE_DIR/syslinux" -type f \( -name '*.conf' -o -name '*.cfg' \) \
            -exec sed -i "s/linux-cachyos/${APHELIO_KERN}/g" {} +
    fi
fi

AIROOT="$PROFILE_DIR/airootfs"

# 1. Binarios y sesión nativa
install -Dm755 "$ROOT_DIR/aphelio-ctl/aphelio-shell"          "$AIROOT/usr/local/bin/aphelio-shell"
install -Dm755 "$ROOT_DIR/aphelio-ctl/aphelio-control-center" "$AIROOT/usr/local/bin/aphelio-control-center"
install -Dm755 "$ROOT_DIR/aphelio-ctl/aphelio-snap-watch"     "$AIROOT/usr/local/bin/aphelio-snap-watch"
install -Dm755 "$ROOT_DIR/aphelio-ctl/aphelio-themer"         "$AIROOT/usr/local/bin/aphelio-themer"
install -Dm755 "$ROOT_DIR/aphelio-ctl/aphelio-hw-detect"      "$AIROOT/usr/local/bin/aphelio-hw-detect"
install -Dm755 "$ROOT_DIR/aphelio-ctl/aphelio-gamemode"       "$AIROOT/usr/local/bin/aphelio-gamemode"
install -Dm755 "$ROOT_DIR/aphelio-ctl/aphelio-apply-branding" "$AIROOT/usr/local/bin/aphelio-apply-branding"
install -Dm755 "$ROOT_DIR/installer/aphelio-installer"      "$AIROOT/usr/local/bin/aphelio-installer"
install -Dm755 "$ROOT_DIR/desktop-aphelio/aphelio-session"  "$AIROOT/usr/local/bin/aphelio-session"

# 1B. Aphelio AppGallery (Store) y Aphelio Control Center
if [[ -d "$ROOT_DIR/aphelio-control" ]]; then
    mkdir -p "$AIROOT/usr/share/aphelio-control"
    cp -af "$ROOT_DIR/aphelio-control/." "$AIROOT/usr/share/aphelio-control/"
fi

if [[ -d "$ROOT_DIR/aphelio-store" ]]; then
    mkdir -p "$AIROOT/usr/share/aphelio-store"
    cp -af "$ROOT_DIR/aphelio-store/." "$AIROOT/usr/share/aphelio-store/"
    printf '#!/bin/bash\nexec python3 /usr/share/aphelio-store/store_app.py "$@"\n' > "$AIROOT/usr/local/bin/aphelio-store"
    chmod 755 "$AIROOT/usr/local/bin/aphelio-store"
    install -Dm644 "$ROOT_DIR/aphelio-store/aphelio-store.desktop" "$AIROOT/usr/share/applications/aphelio-store.desktop"
    install -Dm644 "$ROOT_DIR/aphelio-store/aphelio-store.svg"     "$AIROOT/usr/share/icons/hicolor/scalable/apps/aphelio-store.svg"
fi

if [[ -d "$ROOT_DIR/aphelio-doctor" ]]; then
    mkdir -p "$AIROOT/usr/share/aphelio-doctor"
    cp -af "$ROOT_DIR/aphelio-doctor/." "$AIROOT/usr/share/aphelio-doctor/"
    printf '#!/bin/bash\nexport QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-wayland;xcb}"\nexec python3 /usr/share/aphelio-doctor/main.py "$@"\n' > "$AIROOT/usr/local/bin/aphelio-doctor"
    chmod 755 "$AIROOT/usr/local/bin/aphelio-doctor"
fi

# 1C. Suite Ofimática Aphelio (Aphelio Calc & Aphelio Word)
for office_app in aphelio-calc aphelio-word; do
    if [[ -d "$ROOT_DIR/$office_app" ]]; then
        mkdir -p "$AIROOT/usr/share/$office_app"
        cp -af "$ROOT_DIR/$office_app/." "$AIROOT/usr/share/$office_app/"
        find "$AIROOT/usr/share/$office_app" -type d -name '__pycache__' -exec rm -rf {} +
        install -Dm755 "$ROOT_DIR/aphelio-ctl/$office_app"                    "$AIROOT/usr/local/bin/$office_app"
        install -Dm644 "$ROOT_DIR/$office_app/$office_app.desktop"          "$AIROOT/usr/share/applications/$office_app.desktop"
        install -Dm644 "$ROOT_DIR/$office_app/assets/$office_app.svg"       "$AIROOT/usr/share/icons/hicolor/scalable/apps/$office_app.svg"
    fi
done

if [[ -d "$ROOT_DIR/assets/icons" ]]; then
    install -Dm644 "$ROOT_DIR/assets/icons/aphelio-os.svg"             "$AIROOT/usr/share/icons/hicolor/scalable/apps/aphelio-os.svg"
    install -Dm644 "$ROOT_DIR/assets/icons/aphelio-doctor.svg"         "$AIROOT/usr/share/icons/hicolor/scalable/apps/aphelio-doctor.svg"
    install -Dm644 "$ROOT_DIR/assets/icons/aphelio-control-center.svg" "$AIROOT/usr/share/icons/hicolor/scalable/apps/aphelio-control-center.svg"
fi
mkdir -p "$AIROOT/usr/share/icons/default"
printf '[Icon Theme]\nInherits=Papirus-Dark,Adwaita,hicolor\n' > "$AIROOT/usr/share/icons/default/index.theme"
grep -v '^QT_QPA_PLATFORMTHEME=' "$AIROOT/etc/environment" 2>/dev/null | grep -v '^QT_STYLE_OVERRIDE=' > /tmp/aphelio-env.tmp || true
printf 'QT_QPA_PLATFORMTHEME=kde\nQT_STYLE_OVERRIDE=Breeze\n' >> /tmp/aphelio-env.tmp
install -Dm644 /tmp/aphelio-env.tmp "$AIROOT/etc/environment"
rm -f /tmp/aphelio-env.tmp

if [[ -d "$ROOT_DIR/aphelio-connect" ]]; then
    mkdir -p "$AIROOT/usr/share/aphelio-connect"
    cp -af "$ROOT_DIR/aphelio-connect/." "$AIROOT/usr/share/aphelio-connect/"
    printf '#!/bin/bash\nexec env QT_QPA_PLATFORM=wayland python3 /usr/share/aphelio-connect/main.py "$@"\n' > "$AIROOT/usr/local/bin/aphelio-connect"
    chmod 755 "$AIROOT/usr/local/bin/aphelio-connect"
    mkdir -p "$AIROOT/etc/skel/.config/systemd/user/default.target.wants"
    cat > "$AIROOT/etc/skel/.config/systemd/user/aphelio-connect-bridge.service" <<'EOF'
[Unit]
Description=Aphelio Connect Bridge Daemon (Wayland HTTP/WebSocket)
After=graphical-session.target

[Service]
Type=simple
ExecStart=/usr/bin/python3 /usr/share/aphelio-connect/bridge.py
Restart=on-failure
RestartSec=3

[Install]
WantedBy=default.target
EOF
    ln -sf ../aphelio-connect-bridge.service "$AIROOT/etc/skel/.config/systemd/user/default.target.wants/aphelio-connect-bridge.service"
fi

# Lanzadores .desktop de las apps nativas Aphelio
mkdir -p "$AIROOT/usr/share/applications"
cat > "$AIROOT/usr/share/applications/aphelio-doctor.desktop" <<'EOF'
[Desktop Entry]
Name=Aphelio Doctor
Comment=Diagnóstico, limpieza NVMe y optimización de RAM
Exec=aphelio-doctor
Icon=aphelio-doctor
Terminal=false
Type=Application
Categories=System;Utility;
EOF
cat > "$AIROOT/usr/share/applications/aphelio-connect.desktop" <<'EOF'
[Desktop Entry]
Name=Aphelio Connect
Comment=Ecosistema móvil-PC de baja latencia Wayland
Exec=aphelio-connect
Icon=phone
Terminal=false
Type=Application
Categories=Network;Utility;
EOF
cat > "$AIROOT/usr/share/applications/aphelio-control-center.desktop" <<'EOF'
[Desktop Entry]
Name=Aphelio Control
Comment=Rendimiento, ventiladores, energía y hardware
Exec=aphelio-control-center
Icon=aphelio-control-center
Terminal=false
Type=Application
Categories=System;Settings;
EOF

mkdir -p "$AIROOT/etc/xdg/quickshell/aphelio" "$AIROOT/etc/skel/.config/quickshell/aphelio"
cp -af "$ROOT_DIR/quickshell/aphelio/." "$AIROOT/etc/xdg/quickshell/aphelio/"
cp -af "$ROOT_DIR/quickshell/aphelio/." "$AIROOT/etc/skel/.config/quickshell/aphelio/"

install -Dm644 "$ROOT_DIR/desktop-aphelio/aphelio-desktop.desktop" "$AIROOT/usr/share/wayland-sessions/aphelio-desktop.desktop"
install -Dm644 "$ROOT_DIR/desktop-aphelio/mimeapps.list"           "$AIROOT/etc/skel/.config/mimeapps.list"
install -Dm644 "$ROOT_DIR/desktop-aphelio/mimeapps.list"           "$AIROOT/etc/xdg/mimeapps.list"

install -Dm644 "$ROOT_DIR/aphelio-ctl/aphelio-shell.desktop"       "$AIROOT/usr/share/applications/aphelio-shell.desktop"
install -Dm644 "$ROOT_DIR/installer/aphelio-installer.desktop"     "$AIROOT/usr/share/applications/aphelio-installer.desktop"
install -Dm755 "$ROOT_DIR/installer/aphelio-installer.desktop"     "$AIROOT/etc/skel/Desktop/aphelio-installer.desktop"
install -Dm644 "$ROOT_DIR/installer/aphelio-installer.desktop"     "$AIROOT/etc/skel/.config/autostart/aphelio-installer.desktop"

# 2. Assets & Branding
mkdir -p "$AIROOT/usr/share/aphelio/assets" "$AIROOT/usr/share/pixmaps"
cp -af "$ROOT_DIR/assets/." "$AIROOT/usr/share/aphelio/assets/"
cp -f "$ROOT_DIR/assets/aphelio-icon-256.png" "$AIROOT/usr/share/pixmaps/aphelio-os.png"
cp -f "$ROOT_DIR/assets/aphelio-icon-256.png" "$AIROOT/usr/share/pixmaps/aphelioos.png"

mkdir -p "$AIROOT/usr/local/share/aphelio/branding"
install -Dm644 "$ROOT_DIR/branding/os-release"                "$AIROOT/usr/local/share/aphelio/branding/os-release"
install -Dm644 "$ROOT_DIR/branding/lsb-release"               "$AIROOT/usr/local/share/aphelio/branding/lsb-release"
install -Dm644 "$ROOT_DIR/branding/issue"                     "$AIROOT/usr/local/share/aphelio/branding/issue"
install -Dm644 "$ROOT_DIR/branding/99-aphelio-branding.hook"  "$AIROOT/etc/pacman.d/hooks/99-aphelio-branding.hook"
rm -f "$AIROOT/etc/lsb-release" "$AIROOT/etc/os-release" "$AIROOT/etc/issue"

# 3. GRUB & Plymouth themes
mkdir -p "$AIROOT/usr/share/grub/themes/aphelio" "$AIROOT/usr/share/plymouth/themes/aphelio" "$AIROOT/etc/plymouth"
cp -af "$ROOT_DIR/grub-theme/aphelio/." "$AIROOT/usr/share/grub/themes/aphelio/"
cp -af "$ROOT_DIR/plymouth-theme/."     "$AIROOT/usr/share/plymouth/themes/aphelio/"
cp -f  "$ROOT_DIR/plymouth-theme/plymouthd.conf" "$AIROOT/etc/plymouth/plymouthd.conf"

# 4. Tuning, Seguridad y Sudoers
install -Dm644 "$ROOT_DIR/aphelio-ctl/sysctl/99-aphelio-tuning.conf"      "$AIROOT/etc/sysctl.d/99-aphelio-tuning.conf"
install -Dm644 "$ROOT_DIR/aphelio-ctl/udev/60-aphelio-io.rules"           "$AIROOT/etc/udev/rules.d/60-aphelio-io.rules"
install -Dm644 "$ROOT_DIR/aphelio-ctl/pipewire/99-aphelio-lowlatency.conf" "$AIROOT/etc/pipewire/pipewire.conf.d/99-aphelio-lowlatency.conf"
install -Dm644 "$ROOT_DIR/aphelio-ctl/ananicy/00-aphelio-types.types"     "$AIROOT/etc/ananicy.d/00-aphelio-types.types"
install -Dm644 "$ROOT_DIR/aphelio-ctl/ananicy/50-aphelio-suite.rules"     "$AIROOT/etc/ananicy.d/50-aphelio-suite.rules"
install -Dm644 "$ROOT_DIR/aphelio-ctl/ananicy/aphelio-dev.rules"          "$AIROOT/etc/ananicy.d/99-aphelio-dev.rules"
install -Dm644 "$ROOT_DIR/aphelio-ctl/makepkg-pro.conf"                   "$AIROOT/etc/makepkg.conf.d/99-aphelio.conf"
install -Dm440 "$ROOT_DIR/aphelio-ctl/sudoers/aphelio-ctl"                "$AIROOT/etc/sudoers.d/aphelio-ctl"
install -Dm644 "$ROOT_DIR/aphelio-ctl/polkit/50-aphelio-power.rules"      "$AIROOT/etc/polkit-1/rules.d/50-aphelio-power.rules"
if [[ -f "$ROOT_DIR/aphelio-ctl/earlyoom/earlyoom" ]]; then
    install -Dm644 "$ROOT_DIR/aphelio-ctl/earlyoom/earlyoom" "$AIROOT/etc/default/earlyoom"
fi

# Configuración ZRAM (zstd) al 100% de la RAM física
cat > "$AIROOT/etc/systemd/zram-generator.conf" <<'EOF'
[zram0]
zram-size = ram
compression-algorithm = zstd
swap-priority = 100
fs-type = swap
EOF

# 5. SDDM Autologin hacia Aphelio Desktop (Wayland)
mkdir -p "$AIROOT/etc/sddm.conf.d"
cat > "$AIROOT/etc/sddm.conf.d/aphelio.conf" <<'EOF'
[Autologin]
User=aphelio
Session=aphelio-desktop
Relogin=false

[General]
DisplayServer=wayland
EOF

# 6. Servicios systemd y timers habilitados en el Live ISO
WANTS="$AIROOT/etc/systemd/system/multi-user.target.wants"
TIMERS="$AIROOT/etc/systemd/system/timers.target.wants"
mkdir -p "$WANTS" "$TIMERS" "$AIROOT/etc/systemd/system/bluetooth.target.wants"
ln -sf /usr/lib/systemd/system/NetworkManager.service        "$WANTS/NetworkManager.service"
ln -sf /usr/lib/systemd/system/ufw.service                   "$WANTS/ufw.service"
ln -sf /usr/lib/systemd/system/sshd.service                  "$WANTS/sshd.service"
ln -sf /usr/lib/systemd/system/ananicy-cpp.service           "$WANTS/ananicy-cpp.service"
ln -sf /usr/lib/systemd/system/earlyoom.service              "$WANTS/earlyoom.service"
ln -sf /usr/lib/systemd/system/power-profiles-daemon.service "$WANTS/power-profiles-daemon.service"
ln -sf /usr/lib/systemd/system/avahi-daemon.service          "$WANTS/avahi-daemon.service"
ln -sf /usr/lib/systemd/system/grub-btrfsd.service           "$WANTS/grub-btrfsd.service"
ln -sf /etc/systemd/system/aphelio-live-tune.service         "$WANTS/aphelio-live-tune.service"
ln -sf /usr/lib/systemd/system/fstrim.timer                  "$TIMERS/fstrim.timer"
ln -sf /usr/lib/systemd/system/paccache.timer                "$TIMERS/paccache.timer"
ln -sf /usr/lib/systemd/system/bluetooth.service             "$AIROOT/etc/systemd/system/bluetooth.target.wants/bluetooth.service"
ln -sf /usr/lib/systemd/system/sddm.service                  "$AIROOT/etc/systemd/system/display-manager.service"

# 7. Rama exclusiva de Aphelio OS Lite (XFCE 4 + navegador/video/HDD/seguridad)
if [[ "$EDITION" == "lite" ]]; then
    echo "[Aphelio OS LITE] Aplicando optimizaciones Lite (XFCE 4, VA-API, BBR, UFW, Navegadores)..."
    rm -rf "$AIROOT/etc/sddm.conf.d" \
           "$AIROOT/etc/xdg/quickshell" \
           "$AIROOT/etc/skel/.config/quickshell" \
           "$AIROOT/usr/share/wayland-sessions/aphelio-desktop.desktop"
    rm -f "$AIROOT/etc/systemd/system/display-manager.service" \
          "$AIROOT/etc/environment"

    install -Dm644 "$ROOT_DIR/archiso/pacman-lite.conf"                    "$AIROOT/etc/pacman.conf"
    install -Dm644 "$ROOT_DIR/aphelio-ctl/lite/99-aphelio-lite-tuning.conf" "$AIROOT/etc/sysctl.d/99-aphelio-tuning.conf"
    install -Dm644 "$ROOT_DIR/aphelio-ctl/lite/60-aphelio-lite-io.rules"    "$AIROOT/etc/udev/rules.d/60-aphelio-io.rules"
    install -Dm644 "$ROOT_DIR/aphelio-ctl/makepkg-lite.conf"               "$AIROOT/etc/makepkg.conf.d/99-aphelio.conf"
    install -Dm755 "$ROOT_DIR/aphelio-ctl/lite/aphelio-lite-security"       "$AIROOT/usr/local/bin/aphelio-lite-security"

    mkdir -p "$AIROOT/opt/zen-browser-bin/browser/defaults/preferences" \
             "$AIROOT/opt/zen-browser-bin/browser/extensions" \
             "$AIROOT/usr/lib/firefox/browser/defaults/preferences" \
             "$AIROOT/etc/firefox/policies" \
             "$AIROOT/etc/skel/.config/mpv" \
             "$AIROOT/etc/NetworkManager/conf.d" \
             "$AIROOT/etc/lightdm/lightdm.conf.d" \
             "$AIROOT/etc/profile.d" \
             "$AIROOT/etc/skel/.config/xfce4/terminal" \
             "$AIROOT/etc/skel/.config/autostart"

    install -Dm644 "$ROOT_DIR/aphelio-ctl/lite/aphelio-browser-perf.js" "$AIROOT/opt/zen-browser-bin/browser/defaults/preferences/zz-aphelio-perf.js"
    install -Dm644 "$ROOT_DIR/aphelio-ctl/lite/aphelio-browser-perf.js" "$AIROOT/usr/lib/firefox/browser/defaults/preferences/zz-aphelio-perf.js"
    install -Dm644 "$ROOT_DIR/aphelio-ctl/lite/policies.json"           "$AIROOT/etc/firefox/policies/policies.json"
    ln -sf /usr/lib/firefox/browser/extensions/uBlock0@raymondhill.net.xpi "$AIROOT/opt/zen-browser-bin/browser/extensions/uBlock0@raymondhill.net.xpi"
    install -Dm644 "$ROOT_DIR/aphelio-ctl/lite/mpv.conf"                "$AIROOT/etc/skel/.config/mpv/mpv.conf"

    cat > "$AIROOT/etc/NetworkManager/conf.d/91-aphelio-wifi-perf.conf" <<'EOF'
[connection]
wifi.powersave = 2

[device]
wifi.scan-rand-mac-address=no
EOF

    install -Dm755 "$ROOT_DIR/desktop-xfce/apply-aphelio-xfce.sh"  "$AIROOT/usr/local/bin/apply-aphelio-xfce"
    install -Dm755 "$ROOT_DIR/desktop-xfce/aphelio-lite-center"    "$AIROOT/usr/local/bin/aphelio-lite-center"
    install -Dm644 "$ROOT_DIR/desktop-xfce/aphelio-lite-center.desktop" "$AIROOT/usr/share/applications/aphelio-lite-center.desktop"
    install -Dm755 "$ROOT_DIR/desktop-xfce/aphelio-lite-center.desktop" "$AIROOT/etc/skel/Desktop/aphelio-lite-center.desktop"
    [[ -f "$AIROOT/usr/share/applications/aphelio-doctor.desktop" ]] && install -Dm755 "$AIROOT/usr/share/applications/aphelio-doctor.desktop" "$AIROOT/etc/skel/Desktop/aphelio-doctor.desktop"
    [[ -f "$AIROOT/usr/share/applications/aphelio-store.desktop" ]]  && install -Dm755 "$AIROOT/usr/share/applications/aphelio-store.desktop"  "$AIROOT/etc/skel/Desktop/aphelio-store.desktop"
    install -Dm644 "$ROOT_DIR/desktop-xfce/aphelio-lite-perf.sh"   "$AIROOT/etc/profile.d/aphelio-lite-perf.sh"
    install -Dm644 "$ROOT_DIR/desktop-xfce/lightdm-aphelio-autologin.conf" "$AIROOT/etc/lightdm/lightdm.conf.d/aphelio-autologin.conf"
    install -Dm644 "$ROOT_DIR/desktop-xfce/lightdm-gtk-greeter.conf"       "$AIROOT/etc/lightdm/lightdm-gtk-greeter.conf"
    install -Dm644 "$ROOT_DIR/desktop-xfce/skel/.config/autostart/aphelio-lite-first-boot.desktop" "$AIROOT/etc/skel/.config/autostart/aphelio-lite-first-boot.desktop"
    install -Dm644 "$ROOT_DIR/desktop-xfce/skel/.config/xfce4/terminal/terminalrc"               "$AIROOT/etc/skel/.config/xfce4/terminal/terminalrc"

    sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="Aphelio OS Lite"/' "$AIROOT/usr/local/share/aphelio/branding/os-release" || true
    sed -i 's/^VERSION=.*/VERSION="1.0 (Lite)"/' "$AIROOT/usr/local/share/aphelio/branding/os-release" || true
    ln -sf /usr/lib/systemd/system/lightdm.service "$AIROOT/etc/systemd/system/display-manager.service"
    ln -sf /usr/lib/systemd/system/irqbalance.service "$WANTS/irqbalance.service"
    rm -f "$OUT_DIR"/aphelioos-lite-*.iso
fi

# 8. Copiar pacman.conf con repo [aphelio] OTA al sistema destino (sin [aphelio-local]) y evitar conflictos con aphelio-core
python3 - "$PROFILE_DIR/pacman.conf" "$AIROOT/etc/pacman.conf" <<'PY'
import re, sys
from pathlib import Path
txt = Path(sys.argv[1]).read_text(encoding="utf-8")
txt = re.sub(r"\[aphelio-local\][^\[]*", "", txt, flags=re.S)
out = Path(sys.argv[2])
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(txt, encoding="utf-8")
PY

APHELIO_PKG="$(ls -t "$ROOT_DIR/docs/repo/aphelio-core-"*.pkg.tar.zst 2>/dev/null | head -n1 || true)"
if [[ -n "$APHELIO_PKG" ]] && grep -qx "aphelio-core" "$PROFILE_DIR/packages.x86_64"; then
    while IFS= read -r entry; do
        [[ "$entry" == */ || "$entry" == .* ]] && continue
        rm -f "$AIROOT/$entry"
    done < <(tar --zstd -tf "$APHELIO_PKG")
fi

echo "[Aphelio OS ${EDITION^^}] Construyendo ISO en $OUT_DIR..."
mkarchiso -v -w "$WORK_DIR/iso-work" -o "$OUT_DIR" "$PROFILE_DIR"

echo "[Aphelio OS ${EDITION^^}] ¡ISO generada exitosamente!"
ls -lh "$OUT_DIR"/*.iso

#!/usr/bin/env bash
set -euo pipefail

# Aplica estética "Aphelio Dark Lite" moderna en XFCE 4 (~450 MB RAM)

MARKER_FILE="${HOME}/.config/aphelio-xfce-applied"
if [[ "${1:-}" != "--force" ]] && [[ -f "$MARKER_FILE" ]] && [[ "${APHELIO_AUTOSTART:-0}" == "1" ]]; then
    exit 0
fi

command -v xfconf-query &>/dev/null || exit 0

echo "[Aphelio OS Lite] Configurando estética XFCE 4 Aphelio Dark..."

# 1. Tema GTK + Iconos Papirus-Dark + Fuentes
if [[ -d /usr/share/themes/adw-gtk3-dark ]]; then
    xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s "adw-gtk3-dark"
else
    xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s "Materia-dark"
fi
xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s "Papirus-Dark"
xfconf-query -c xsettings -p /Gtk/FontName -n -t string -s "Inter 10"
xfconf-query -c xsettings -p /Gtk/MonospaceFontName -n -t string -s "JetBrainsMono Nerd Font 10"

# 2. Gestor de ventanas ágil (4 escritorios, snap, compositor inteligente)
if [[ -d /usr/share/themes/Materia-dark ]]; then
    xfconf-query -c xfwm4 -p /general/theme -n -t string -s "Materia-dark"
fi
xfconf-query -c xfwm4 -p /general/workspace_count -n -t int -s 4

COMP_MODE=true
if [[ "$(nproc 2>/dev/null || echo 4)" -le 2 ]] || grep -qiE "GM45|G45|965GM|945GM|Mobile Intel" /sys/class/drm/card*/device/uevent 2>/dev/null; then
    COMP_MODE=false
fi
xfconf-query -c xfwm4 -p /general/use_compositing -n -t bool -s "$COMP_MODE"
xfconf-query -c xfwm4 -p /general/vblank_mode -n -t string -s "off"
xfconf-query -c xfwm4 -p /general/unredirect_overlays -n -t bool -s true
xfconf-query -c xfwm4 -p /general/zoom_desktop -n -t bool -s false
xfconf-query -c xfwm4 -p /general/show_frame_shadow -n -t bool -s false
xfconf-query -c xfwm4 -p /general/show_popup_shadow -n -t bool -s false
xfconf-query -c xfwm4 -p /general/snap_to_border -n -t bool -s true
xfconf-query -c xfwm4 -p /general/snap_to_windows -n -t bool -s true
xfconf-query -c xfwm4 -p /general/button_layout -n -t string -s "O|HMC"

# 3. Wallpaper Aphelio en todos los monitores activos
WALLPAPER=""
for cand in \
    "/usr/share/aphelio/assets/aphelio-wallpaper.png" \
    "/usr/share/aphelio/assets/wallpapers/aphelio-wallpaper.png" \
    "/usr/share/aphelio/assets/wallpapers/aphelio-eclipse.jpg"; do
    if [[ -f "$cand" ]]; then WALLPAPER="$cand"; break; fi
done
if [[ -z "$WALLPAPER" ]] && [[ -d /usr/share/aphelio/assets/wallpapers ]]; then
    WALLPAPER="$(find /usr/share/aphelio/assets/wallpapers -maxdepth 1 -type f \( -name '*.png' -o -name '*.jpg' \) | head -n1 || true)"
fi
if [[ -n "$WALLPAPER" ]] && [[ -f "$WALLPAPER" ]]; then
    for prop in $(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep "last-image$" || true); do
        xfconf-query -c xfce4-desktop -p "$prop" -s "$WALLPAPER" || true
    done
    MONITORS="$(xrandr --listmonitors 2>/dev/null | awk 'NR>1 {print $NF}' || true)"
    for mon in ${MONITORS:-Virtual-1}; do
        for ws in 0 1 2 3; do
            xfconf-query -c xfce4-desktop -p "/backdrop/screen0/monitor${mon}/workspace${ws}/last-image" -n -t string -s "$WALLPAPER" || true
            xfconf-query -c xfce4-desktop -p "/backdrop/screen0/monitor${mon}/workspace${ws}/image-style" -n -t int -s 5 || true
        done
    done
fi

# 4. Panel superior oscuro minimalista (34px) + Whisker Menu con logo Aphelio OS
xfconf-query -c xfce4-panel -p /panels/panel-1/size -n -t int -s 34 || true
xfconf-query -c xfce4-panel -p /panels/panel-1/background-style -n -t int -s 1 || true
xfconf-query -c xfce4-panel -p /panels/panel-1/background-rgba -n -t double -t double -t double -t double -s 0.04 -s 0.05 -s 0.09 -s 0.94 || true

if xfconf-query -c xfce4-panel -p /plugins/plugin-1 2>/dev/null | grep -qx "applicationsmenu"; then
    xfconf-query -c xfce4-panel -p /plugins/plugin-1 -s "whiskermenu" || true
fi
mkdir -p "${HOME}/.config/xfce4/panel"
cat > "${HOME}/.config/xfce4/panel/whiskermenu-1.rc" <<'EOF'
button-title= Aphelio
button-icon=/usr/share/pixmaps/aphelio-os.png
show-button-title=true
show-button-icon=true
position-search-alternate=true
position-commands-alternate=true
menu-width=520
menu-height=540
menu-opacity=95
favorites=zen.desktop,firefox.desktop,xfce4-terminal.desktop,thunar.desktop,aphelio-lite-center.desktop
EOF

# 5. Atajos rápidos modernos
xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/Super_L" -n -t string -s "xfce4-popup-whiskermenu" || true
xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Super>Return" -n -t string -s "xfce4-terminal" || true
xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Super>e" -n -t string -s "thunar" || true
xfconf-query -c xfce4-keyboard-shortcuts -p "/commands/custom/<Super>b" -n -t string -s "zen-browser" || true

# 6. Navegador por defecto -> Zen Browser (o Firefox si no está)
if command -v xdg-settings &>/dev/null; then
    if [[ -f /usr/share/applications/zen.desktop ]]; then
        xdg-settings set default-web-browser zen.desktop || true
    elif [[ -f /usr/share/applications/firefox.desktop ]]; then
        xdg-settings set default-web-browser firefox.desktop || true
    fi
fi

xfce4-panel -r >/dev/null 2>&1 || true

mkdir -p "$(dirname "$MARKER_FILE")"
date -Iseconds > "$MARKER_FILE"
echo "[Aphelio OS Lite] Estética aplicada."

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

FloatingWindow {
    id: settingsWin

    visible: Theme.settingsOpen
    title: "Ajustes — Aphelio OS"
    implicitWidth: 980
    implicitHeight: 650
    minimumSize: Qt.size(760, 500)
    color: "transparent"

    property string section: "home"
    property string appearanceSubTab: "theme" // theme | ui | motion | borders
    property string dockSubTab: "general"     // general | behavior | layout | shape | effects | focus
    property string lockSubTab: "general"     // general | auth | bg | widgets
    property string shotSubTab: "capture"     // capture | output
    property string shellSubTab: "general"    // general | kbd | clip | presets
    property string searchQuery: ""
    property bool dockAppPickerOpen: false
    property string dockAppQuery: ""
    property bool colorWheelOpen: false
    property string colorWheelTarget: "accent" // accent | menu | bar | dock
    property real cwH: 0.0
    property real cwS: 0.8
    property real cwV: 0.9
    readonly property color cwColor: Qt.hsva(cwH, cwS, cwV, 1.0)

    function openColorWheel(target, initCol) {
        colorWheelTarget = target;
        const c = Qt.color(initCol || "#38bdf8");
        cwH = (c.hsvHue >= 0) ? c.hsvHue : 0.0;
        cwS = c.hsvSaturation;
        cwV = c.hsvValue;
        colorWheelOpen = true;
    }

    function applyColorWheel() {
        const hex = cwColor.toString();
        if (colorWheelTarget === "accent") {
            Theme.accent = hex;
            Theme.accentLight = Qt.lighter(hex, 1.35);
        } else if (colorWheelTarget === "menu") {
            Theme.surfaceBase = hex;
        } else if (colorWheelTarget === "bar") {
            Theme.customBarColor = hex;
        } else if (colorWheelTarget === "dock") {
            Theme.customDockColor = hex;
        }
        Theme.settingsChanged();
    }
    readonly property var dockBuiltinCatalog: ({
        "kitty":    { id: "kitty",    name: "Kitty",         icon: "kitty",              cmd: ["kitty"],             match: "kitty" },
        "dolphin":  { id: "dolphin",  name: "Dolphin",       icon: "org.kde.dolphin",    cmd: ["env", "QT_QPA_PLATFORMTHEME=kde", "QT_STYLE_OVERRIDE=Breeze", "dolphin"],           match: "dolphin" },
        "zen":      { id: "zen",      name: "Zen Browser",   icon: "zen-browser",        cmd: ["zen-browser"],       match: "zen" },
        "kate":     { id: "kate",     name: "Kate",          icon: "kate",               cmd: ["kate"],            match: "kate" },
        "obsidian": { id: "obsidian", name: "Obsidian",      icon: "obsidian",           cmd: ["obsidian"],          match: "obsidian" },
        "btop":     { id: "btop",     name: "Monitor btop",  icon: "btop",               cmd: ["kitty", "-e", "btop"], match: "btop" },
        "firefox":  { id: "firefox",  name: "Firefox",       icon: "firefox",            cmd: ["firefox"],           match: "firefox" },
        "code":     { id: "code",     name: "VS Code",       icon: "visual-studio-code", cmd: ["code"],              match: "code" },
        "spotify":  { id: "spotify",  name: "Spotify",       icon: "spotify",            cmd: ["spotify"],           match: "spotify" },
        "settings": { id: "settings", name: "Ajustes Shell", icon: "preferences-system", act: "settings",            match: "" }
    })
    property bool advancedMode: true
    property bool ufwNotifyOnDone: false
    property string kernelRelease: "linux-cachyos"
    property string uptimeStr: "Activo"
    property string diskInfo: "-- / --"
    property string outputName: "Virtual-1"
    property string outputRes: "1920x1080"
    property var availableModes: ["1920x1080", "1600x900", "1366x768", "1280x720"]
    property var vpnList: []
    property var wifiList: []
    property string selectedWifiSsid: ""
    property var btDevices: []
    property bool wifiScanning: false
    property bool btScanning: false
    property bool hasPositioned: false

    function applyNaturalScroll(enabled) {
        Theme.naturalScroll = enabled;
        Theme.settingsChanged();
        const val = enabled ? "yes" : "no";
        Quickshell.execDetached([
            "bash", "-c",
            "sed -i 's|<naturalScroll>[^<]*</naturalScroll>|<naturalScroll>" + val + "</naturalScroll>|g' \"$HOME/.config/aphelio/labwc/rc.xml\" && LABWC_PID=\"${LABWC_PID:-$(pgrep -x labwc | head -n1)}\" labwc --reconfigure || true"
        ]);
    }

    Process {
        id: wifiScanProc
        command: ["bash", "-c", "nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list --rescan yes 2>/dev/null | head -n 12 || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                settingsWin.wifiScanning = false;
                const arr = [];
                const seen = {};
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (!l) continue;
                    const p = l.split(":");
                    if (p.length >= 4 && p[1] && !seen[p[1]]) {
                        seen[p[1]] = true;
                        arr.push({ active: p[0] === "*", ssid: p[1], signal: p[2], sec: p[3] || "Abierta" });
                    }
                }
                settingsWin.wifiList = arr;
            }
        }
    }

    Process {
        id: btScanProc
        command: ["bash", "-c", "bluetoothctl --timeout 4 scan on >/dev/null 2>&1 || true; bluetoothctl devices 2>/dev/null | head -n 10 || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                settingsWin.btScanning = false;
                const arr = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (!l.startsWith("Device ")) continue;
                    const rest = l.slice(7);
                    const sp = rest.indexOf(" ");
                    if (sp > 0) {
                        arr.push({ mac: rest.slice(0, sp), name: rest.slice(sp + 1) });
                    }
                }
                settingsWin.btDevices = arr;
            }
        }
    }

    readonly property var colorSchemes: [
        { id: "vibrant",     label: "Vibrante" },
        { id: "content",     label: "M3 Contenido" },
        { id: "tonal-spot",  label: "M3 Punto tonal" },
        { id: "fruit-salad", label: "M3 Ensalada de frutas" },
        { id: "rainbow",     label: "M3 Arcoíris" },
        { id: "monochrome",  label: "M3 Monocromo" },
        { id: "obsidian",    label: "M3 Obsidiana" },
        { id: "faithful",    label: "Fiel" },
        { id: "soft",        label: "Suave" },
        { id: "expressive",  label: "Disfuncional" },
        { id: "muted",       label: "Atenuado" }
    ]

    function colorSchemeLabel(id) {
        for (let i = 0; i < colorSchemes.length; i++) {
            if (colorSchemes[i].id === id) return colorSchemes[i].label;
        }
        return "Vibrante";
    }

    readonly property var navItems: [
        { id: "home",       label: "󰋜  Inicio",               keys: "inicio home resumen bienvenido presets estilos rapido" },
        { id: "appearance", label: "󰏘  Apariencia",           keys: "tema colores paleta oled negro puro transparencia opacidad animaciones bordes" },
        { id: "wallpaper",  label: "󰸉  Fondo de Pantalla",    keys: "wallpaper fondo carpeta dolphin carrusel" },
        { id: "desktop",    label: "󰍹  Escritorio",           keys: "reloj escritorio widgets menu contextual" },
        { id: "lock",       label: "󰌾  Lock Screen",          keys: "bloqueo reloj segundos media inactividad apagar suspender contraseña" },
        { id: "dock",       label: "󱗼  Dock",                 keys: "dock iconos escala intellihide oculto borde" },
        { id: "bar",        label: "󰕮  Barra y Paneles",      keys: "barra gota notch pills flotante rectangular altura margen autohide" },
        { id: "launcher",   label: "󰀻  Lanzador",             keys: "lanzador aplicaciones columnas busqueda" },
        { id: "notifications", label: "󰂚  Notificaciones y OSD", keys: "notificaciones dnd no molestar osd duracion volumen brillo" },
        { id: "screenshot", label: "󰹑  Captura de pantalla",  keys: "captura screenshot grim slurp portapapeles" },
        { id: "display",    label: "󰃠  Pantalla y Color",     keys: "brillo resolucion temperatura color frio calido luz nocturna" },
        { id: "network",    label: "󰖩  Red, VPN y Bluetooth", keys: "wifi internet vpn wireguard bluetooth modo avion firewall ufw" },
        { id: "audio",      label: "󰕾  Audio y Media",        keys: "audio volumen silencio pipewire pavucontrol" },
        { id: "keybinds",   label: "󰌌  Atajos de teclado",    keys: "atajos teclado shortcuts super labwc" },
        { id: "shell",      label: "󰒋  Shell y Perfiles",     keys: "shell presets gota islas minimalista reiniciar" },
        { id: "system",     label: "󰒓  Sistema y Energía",    keys: "cpu gpu ram disco kernel energia turbo ahorro btop doctor" },
        { id: "about",      label: "󰋼  Acerca de Aphelio",    keys: "acerca version subsistemas" }
    ]

    function matchesNav(item) {
        const q = searchQuery.trim().toLowerCase();
        if (q.length === 0) return true;
        return item.label.toLowerCase().indexOf(q) !== -1 || item.keys.indexOf(q) !== -1;
    }

    function resetCurrentSection() {
        if (section === "appearance") {
            Theme.glassOpacity = 0.62;
            Theme.oledBlack = false;
            Theme.animScale = 1.0;
            Theme.menuRadius = 24;
            Theme.applyWallpaper(Theme.currentWallpaper);
        } else if (section === "bar") {
            Theme.barStyle = "pills";
            Theme.barPosition = "top";
            Theme.barHeight = 46;
            Theme.barMargin = 12;
            Theme.barIconScale = 1.0;
            Theme.barAutohide = false;
        } else if (section === "dock") {
            Theme.dockMode = "intellihide";
            Theme.dockScale = 1.0;
            Theme.dockIconSize = 40;
            Theme.dockMargin = 8;
        } else if (section === "lock") {
            Theme.lockClockStyle = "bold";
            Theme.lockClock24h = true;
            Theme.lockClockAccent = false;
            Theme.lockShowSeconds = true;
            Theme.lockShowMedia = true;
            Theme.idleLockMin = 5;
            Theme.idleScreenOffMin = 0;
            Theme.idleSleepMin = 0;
        } else if (section === "display") {
            applyScreenTemp(6500);
        }
        Theme.settingsChanged();
        Theme.notify("Ajustes", "Sección restablecida", "Valores predeterminados restaurados.");
    }

    function applyScreenTemp(kelvin) {
        Theme.screenTempK = kelvin;
        Theme.nightLightActive = (kelvin < 6000);
        Theme.settingsChanged();
        Quickshell.execDetached([
            "bash", "-c",
            "pkill -x gammastep 2>/dev/null || true; "
            + "if [ " + kelvin + " -ne 6500 ] && command -v gammastep >/dev/null 2>&1; then "
            + "setsid gammastep -O " + kelvin + " </dev/null >/dev/null 2>&1 & "
            + "fi"
        ]);
    }

    function applyLabwcRadius(rad) {
        Theme.cornerRadius = rad;
        Theme.settingsChanged();
        Quickshell.execDetached([
            "bash", "-c",
            "sed -i 's|<cornerRadius>[0-9]*</cornerRadius>|<cornerRadius>" + rad + "</cornerRadius>|' \"$HOME/.config/aphelio/labwc/rc.xml\" && LABWC_PID=\"${LABWC_PID:-$(pgrep -x labwc | head -n1)}\" labwc --reconfigure || true"
        ]);
        Theme.notify("Apariencia", "Redondeo actualizado (" + rad + "px)", "Regla aplicada en compositor Wayland.");
    }

    function applyIdleConfig() {
        Theme.settingsChanged();
        Theme.idleConfigChanged();
    }

    Process {
        id: sysMetaProc
        command: [
            "bash", "-c",
            "echo KERNEL:$(uname -r); "
            + "echo UPTIME:$(uptime -p 2>/dev/null | sed 's/^up //'); "
            + "echo DISK:$(df -h / | awk 'NR==2 {print $3 \" / \" $2 \" (\" $5 \")\"}')"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (l.startsWith("KERNEL:")) settingsWin.kernelRelease = l.slice(7);
                    else if (l.startsWith("UPTIME:") && l.length > 7) settingsWin.uptimeStr = l.slice(7);
                    else if (l.startsWith("DISK:") && l.length > 5) settingsWin.diskInfo = l.slice(5);
                }
            }
        }
    }

    Process {
        id: resProc
        command: [
            "bash", "-c",
            "if command -v wlr-randr >/dev/null 2>&1; then "
            + "wlr-randr | awk '/^[^ ]/{out=$1} /current/{print \"CUR:\" out \":\" $1} /[0-9]+x[0-9]+ px/{print \"MODE:\" $1}' | head -n 16; "
            + "fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                const modes = [];
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (l.startsWith("CUR:")) {
                        const parts = l.slice(4).split(":");
                        if (parts.length >= 2) {
                            settingsWin.outputName = parts[0];
                            settingsWin.outputRes = parts[1];
                        }
                    } else if (l.startsWith("MODE:")) {
                        const m = l.slice(5);
                        if (m && modes.indexOf(m) === -1) modes.push(m);
                    }
                }
                if (modes.length > 0) settingsWin.availableModes = modes.slice(0, 8);
            }
        }
    }

    Process {
        id: vpnProc
        command: ["bash", "-c", "nmcli -t -f NAME,TYPE,STATE con show 2>/dev/null | grep -E ':(vpn|wireguard):' || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const arr = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (!l) continue;
                    const p = l.split(":");
                    if (p.length >= 3) {
                        arr.push({ name: p[0], type: p[1], active: p[2] === "activated" });
                    }
                }
                settingsWin.vpnList = arr;
            }
        }
    }

    Process {
        id: ufwCheckProc
        command: ["bash", "-c", "sudo -n ufw status 2>/dev/null | grep -qi 'Status: active' && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const active = (text.trim() === "1");
                Theme.ufwActive = active;
                if (settingsWin.ufwNotifyOnDone) {
                    settingsWin.ufwNotifyOnDone = false;
                    Theme.notify("Aphelio Shield", active ? "Firewall UFW Activado" : "Firewall UFW Desactivado", active ? "Estado verificado en tiempo real." : "Firewall detenido por el usuario.");
                }
            }
        }
    }

    Process {
        id: ufwToggleProc
        onExited: function() {
            settingsWin.ufwNotifyOnDone = true;
            ufwCheckProc.running = true;
        }
    }

    Timer {
        id: metaRefreshTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (!settingsWin.visible) return;
            ufwCheckProc.running = true;
            sysMetaProc.running = true;
            resProc.running = true;
            vpnProc.running = true;
        }
    }

    onVisibleChanged: {
        if (visible) {
            if (!hasPositioned) {
                settingsPanel.x = Math.max(16, (settingsWin.width - settingsPanel.width) / 2);
                settingsPanel.y = Math.max(16, (settingsWin.height - settingsPanel.height) / 2);
                hasPositioned = true;
            }
            ufwNotifyOnDone = false;
            metaRefreshTimer.restart();
            settingsPanel.forceActiveFocus();
        }
    }

    component SettingToggleCard: Rectangle {
        property string titleText: ""
        property string subtitleText: ""
        property string iconGlyph: "󰒓"
        property bool checked: false
        signal toggled(bool nextVal)

        width: parent.width
        height: 58
        radius: 16
        color: Theme.cardBg
        border.width: 1
        border.color: checked ? Theme.accent : Theme.borderSubtle

        Item {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14

            Rectangle {
                id: icBox
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                radius: 12
                color: checked ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.06)
                Text {
                    anchors.centerIn: parent
                    text: iconGlyph
                    color: checked ? Theme.accentLight : Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 16
                }
            }

            Column {
                anchors.left: icBox.right
                anchors.leftMargin: 12
                anchors.right: swPill.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    width: parent.width
                    text: titleText
                    color: Theme.textPrimary
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: subtitleText
                    color: Theme.textMuted
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                id: swPill
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 46
                height: 26
                radius: 13
                color: checked ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                Behavior on color { ColorAnimation { duration: 160 } }

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    x: checked ? parent.width - width - 3 : 3
                    color: checked ? "#090d16" : Theme.textPrimary
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: toggled(!checked)
                }
            }
        }
    }

    Rectangle {
        id: settingsPanel
        anchors.fill: parent
        radius: Theme.menuRadius
        color: Theme.layoutProfile === "windows"
            ? Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.03), Math.min(1, Theme.surfaceBase.g + 0.03), Math.min(1, Theme.surfaceBase.b + 0.04), 0.99)
            : "transparent"
        border.width: 1
        border.color: Theme.borderSubtle
        focus: true
        Keys.onEscapePressed: Theme.settingsOpen = false

        FrostedGlass {
            visible: Theme.layoutProfile !== "windows"
            anchors.fill: parent
            panelX: 0
            panelY: 0
            screenW: settingsWin.width
            screenH: settingsWin.height
            cornerRadius: settingsPanel.radius
        }

        Column {
            anchors.fill: parent
            spacing: 0

            // Barra de título ARRASTRABLE estilo Noctalia + Quickshell
            Item {
                width: parent.width
                height: 50

                MouseArea {
                    anchors.fill: parent
                    anchors.rightMargin: 280
                    cursorShape: Qt.SizeAllCursor
                    onPressed: settingsWin.startSystemMove()
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 9
                        height: 9
                        radius: 4.5
                        color: Theme.accent
                    }
                    Text {
                        text: "Ajustes — Aphelio OS"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 14
                        font.bold: true
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: qsTag.implicitWidth + 14
                        height: 20
                        radius: 10
                        color: Theme.accentSoft
                        Text {
                            id: qsTag
                            anchors.centerIn: parent
                            text: "Aphelio Shell · Wayland"
                            color: Theme.accentLight
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰇀 Arrastra para mover"
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                    }
                }

                // Controles derechos: Avanzado + Restablecer + Centrar + Cerrar
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Avanzado"
                            color: Theme.textSecondary
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                        }
                        Rectangle {
                            width: 38
                            height: 20
                            radius: 10
                            color: settingsWin.advancedMode ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                            Rectangle {
                                width: 14
                                height: 14
                                radius: 7
                                anchors.verticalCenter: parent.verticalCenter
                                x: settingsWin.advancedMode ? parent.width - width - 3 : 3
                                color: settingsWin.advancedMode ? "#090d16" : Theme.textPrimary
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: settingsWin.advancedMode = !settingsWin.advancedMode
                            }
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: rstTxt.implicitWidth + 18
                        height: 28
                        radius: 14
                        color: rstHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                        Text {
                            id: rstTxt
                            anchors.centerIn: parent
                            text: "Restablecer página"
                            color: Theme.textSecondary
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            font.bold: true
                        }
                        HoverHandler { id: rstHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: settingsWin.resetCurrentSection()
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: ctrHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        Text {
                            anchors.centerIn: parent
                            text: "󰆾"
                            color: Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }
                        HoverHandler { id: ctrHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                settingsWin.width = 980;
                                settingsWin.height = 650;
                            }
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: minBtnHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        Text {
                            anchors.centerIn: parent
                            text: "󰖰"
                            color: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }
                        HoverHandler { id: minBtnHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: settingsWin.minimized = true
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: maxBtnHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        Text {
                            anchors.centerIn: parent
                            text: settingsWin.maximized ? "󰖯" : "󰖲"
                            color: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }
                        HoverHandler { id: maxBtnHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: settingsWin.maximized = !settingsWin.maximized
                        }
                    }

                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: clsBtnHov.hovered ? Qt.rgba(244 / 255, 63 / 255, 94 / 255, 0.35) : Qt.rgba(1, 1, 1, 0.1)
                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            color: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }
                        HoverHandler { id: clsBtnHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Theme.settingsOpen = false
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.borderSubtle
            }

            Row {
                width: parent.width
                height: parent.height - 51

                // SIDEBAR IZQUIERDO COMPLETO CON BUSCADOR (ESTILO NOCTALIA)
                Rectangle {
                    width: 248
                    height: parent.height
                    color: Qt.rgba(0, 0, 0, 0.24)
                    bottomLeftRadius: settingsPanel.radius

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Perfil de usuario en la barra lateral
                        Rectangle {
                            width: parent.width
                            height: 54
                            radius: 14
                            color: Qt.rgba(1, 1, 1, 0.05)
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Row {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 10

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 34
                                    height: 34
                                    radius: 17
                                    color: Theme.accentSoft
                                    border.width: 1.5
                                    border.color: Theme.accent
                                    IconImage {
                                        anchors.centerIn: parent
                                        source: "file:///usr/share/aphelio/assets/aphelio-icon-256.png"
                                        implicitSize: 22
                                        mipmap: true
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1
                                    Text {
                                        text: Quickshell.env("USER") || "aphelio"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Aphelio Wayland • Perfil"
                                        color: Theme.accentLight
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                    }
                                }
                            }
                        }

                        // Barra de búsqueda real
                        Rectangle {
                            width: parent.width
                            height: 36
                            radius: 12
                            color: Qt.rgba(1, 1, 1, 0.06)
                            border.width: 1
                            border.color: searchBox.activeFocus ? Theme.accent : Theme.borderSubtle

                            Text {
                                id: srchIcon
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰍉"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                            }

                            TextInput {
                                id: searchBox
                                anchors.left: srchIcon.right
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                verticalAlignment: Text.AlignVCenter
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                clip: true
                                onTextChanged: settingsWin.searchQuery = text

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Buscar configuración..."
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    visible: searchBox.text.length === 0
                                }
                            }
                        }

                        Flickable {
                            width: parent.width
                            height: parent.height - 110
                            contentWidth: width
                            contentHeight: sbCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            Column {
                                id: sbCol
                                width: parent.width
                                spacing: 4

                                Repeater {
                                    model: settingsWin.navItems
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: settingsWin.section === modelData.id
                                        visible: settingsWin.matchesNav(modelData)
                                        width: parent.width
                                        height: 34
                                        radius: 10
                                        color: act ? Theme.accent : (sbHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 12
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        HoverHandler { id: sbHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                settingsWin.section = modelData.id;
                                                rightFlick.contentY = 0;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // CONTENIDO DERECHO CON SCROLL SUAVE
                Flickable {
                    id: rightFlick
                    width: parent.width - 248
                    height: parent.height
                    clip: true
                    contentWidth: width
                    contentHeight: rightContentCol.implicitHeight + 48
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: rightContentCol
                        width: parent.width - 48
                        x: 24
                        y: 20
                        spacing: 16

                        // ==========================================
                        // 0. INICIO / HOME DASHBOARD
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "home"
                            width: parent.width
                            spacing: 16

                            // Hero de bienvenida con banner estilizado
                            Rectangle {
                                width: parent.width
                                height: 134
                                radius: 20
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle
                                clip: true

                                // Fondo degradado sutil con acento
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) }
                                        GradientStop { position: 0.6; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.06) }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 18
                                    spacing: 16

                                    // Avatar / Emblema Aphelio
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 68
                                        height: 68
                                        radius: 34
                                        color: Theme.accentSoft
                                        border.width: 2
                                        border.color: Theme.accent

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰣇"
                                            color: Theme.accentLight
                                            font.family: Theme.fontMono
                                            font.pixelSize: 30
                                        }
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 230
                                        spacing: 6

                                        Text {
                                            text: "¡Hola, aphelio!"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 20
                                            font.bold: true
                                        }
                                        Text {
                                            text: "Aphelio OS • Wayland Compositor"
                                            color: Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                        }
                                        Row {
                                            spacing: 8
                                            Rectangle {
                                                height: 22
                                                width: pillSchTxt.implicitWidth + 16
                                                radius: 11
                                                color: Theme.accentSoft
                                                border.width: 1
                                                border.color: Theme.accent
                                                Text {
                                                    id: pillSchTxt
                                                    anchors.centerIn: parent
                                                    text: "󰏘  " + settingsWin.colorSchemeLabel(Theme.colorScheme)
                                                    color: Theme.accentLight
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                }
                                            }
                                            Rectangle {
                                                height: 22
                                                width: pillUpTxt.implicitWidth + 16
                                                radius: 11
                                                color: Qt.rgba(1, 1, 1, 0.07)
                                                border.width: 1
                                                border.color: Theme.borderSubtle
                                                Text {
                                                    id: pillUpTxt
                                                    anchors.centerIn: parent
                                                    text: "󰅐  " + settingsWin.uptimeStr
                                                    color: Theme.textSecondary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 10
                                                }
                                            }
                                        }
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 132
                                        spacing: 8

                                        Rectangle {
                                            width: parent.width
                                            height: 32
                                            radius: 12
                                            color: hmHubHov.hovered ? Theme.accentLight : Theme.accent
                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰕮  Centro"
                                                color: "#090d16"
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            HoverHandler { id: hmHubHov }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.settingsOpen = false;
                                                    Theme.hubOpen = true;
                                                }
                                            }
                                        }

                                        Rectangle {
                                            width: parent.width
                                            height: 32
                                            radius: 12
                                            color: hmCarHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                                            border.width: 1
                                            border.color: hmCarHov.hovered ? Theme.accent : Theme.borderSubtle
                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰸉  Wallpapers"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            HoverHandler { id: hmCarHov }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.settingsOpen = false;
                                                    Theme.carouselOpen = true;
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Banner informativo
                            Rectangle {
                                width: parent.width
                                height: 54
                                radius: 14
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                border.width: 1
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 12

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 30
                                        height: 30
                                        radius: 15
                                        color: Theme.accent
                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰌵"
                                            color: "#090d16"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 15
                                        }
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2
                                        Text {
                                            text: "Hazlo tuyo"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        Text {
                                            text: "10 esquemas de color dinámicos, perfiles visuales y atajos listos."
                                            color: Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }

                            // Perfil de Diseño del Sistema: Aphelio OS vs Minimalista (Windows)
                            Text {
                                text: "Diseño del Escritorio"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Row {
                                width: parent.width
                                spacing: 12
                                Repeater {
                                    model: [
                                        { id: "aphelio", label: "Aphelio OS (Por defecto)", sub: "Guarda y restaura tu perfil actual completo" },
                                        { id: "windows", label: "Minimalista (Windows)",    sub: "Barra inferior clásica, menú inicio y escritorio limpio" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: Theme.layoutProfile === modelData.id
                                        width: (parent.width - 12) / 2
                                        height: 92
                                        radius: 16
                                        color: act ? Theme.accentSoft : Theme.cardBg
                                        border.width: act ? 2 : 1
                                        border.color: act ? Theme.accent : Theme.borderSubtle

                                        Column {
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 6
                                            Row {
                                                width: parent.width
                                                spacing: 8
                                                Rectangle {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 22; height: 22; radius: 7
                                                    color: act ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData.id === "aphelio" ? "󰕮" : "󰖳"
                                                        color: act ? "#090d16" : Theme.textPrimary
                                                        font.family: Theme.fontMono
                                                        font.pixelSize: 12
                                                    }
                                                }
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: modelData.label
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                            }
                                            Text {
                                                width: parent.width
                                                text: modelData.sub
                                                color: Theme.textMuted
                                                font.family: Theme.fontSans
                                                font.pixelSize: 10
                                                wrapMode: Text.WordWrap
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Theme.applyLayoutProfile(modelData.id)
                                        }
                                    }
                                }
                            }

                            // Grid 2x2 de accesos rápidos
                            Grid {
                                width: parent.width
                                columns: 2
                                columnSpacing: 12
                                rowSpacing: 12

                                Repeater {
                                    model: [
                                        { target: "appearance", icon: "󰏘", title: "Tema y Colores",  sub: "Esquema: " + settingsWin.colorSchemeLabel(Theme.colorScheme) },
                                        { target: "wallpaper",  icon: "󰸉", title: "Wallpapers",      sub: "Fondos, videos y tono" },
                                        { target: "bar",        icon: "󰕮", title: "Barra y Paneles", sub: "Estilo: " + Theme.barStyle },
                                        { target: "lock",       icon: "󰌾", title: "Bloqueo",         sub: "Reloj, seguridad y widgets" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: (rightContentCol.width - 12) / 2
                                        height: 70
                                        radius: 16
                                        color: qaHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : Theme.cardBg
                                        border.width: 1
                                        border.color: qaHov.hovered ? Theme.accent : Theme.borderSubtle
                                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                        Row {
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 12

                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 40
                                                height: 40
                                                radius: 12
                                                color: Theme.accentSoft
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.icon
                                                    color: Theme.accentLight
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 18
                                                }
                                            }
                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 2
                                                Text {
                                                    text: modelData.title
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                                Text {
                                                    text: modelData.sub
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                }
                                            }
                                        }
                                        HoverHandler { id: qaHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                settingsWin.section = modelData.target;
                                                rightFlick.contentY = 0;
                                            }
                                        }
                                    }
                                }
                            }

                            // Estilos Visuales Rápidos con Mini-Mockups (como en el video)
                            Text {
                                text: "Estilos Visuales Rápidos"
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 14
                                font.bold: true
                            }

                            Row {
                                width: parent.width
                                spacing: 10

                                Repeater {
                                    model: [
                                        { id: "vibrant",  title: "Vibrante",  desc: "Color vivo",   bg: "#161124", card: "#281e42", acc: Theme.accent,    oled: false, op: 0.62 },
                                        { id: "rainbow",  title: "Aurora",    desc: "Tono dual",    bg: "#0f172a", card: "#1e293b", acc: "#38bdf8",       oled: false, op: 0.56 },
                                        { id: "expressive", title: "OLED Puro", desc: "Negro total", bg: "#020305", card: "#0d1117", acc: Theme.accentLight, oled: true, op: 0.92 },
                                        { id: "soft",     title: "Suave",     desc: "Pastel sutil", bg: "#1c1f2b", card: "#2b3042", acc: "#c4b5fd",       oled: false, op: 0.50 }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isSel: Theme.colorScheme === modelData.id && Theme.oledBlack === modelData.oled
                                        width: (rightContentCol.width - 30) / 4
                                        height: 128
                                        radius: 16
                                        color: Theme.cardBg
                                        border.width: isSel ? 2 : 1
                                        border.color: (isSel || stHov.hovered) ? Theme.accent : Theme.borderSubtle

                                        Column {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 8

                                            // Mini-mockup UI
                                            Rectangle {
                                                width: parent.width
                                                height: 68
                                                radius: 10
                                                color: modelData.bg
                                                border.width: 1
                                                border.color: Qt.rgba(1, 1, 1, 0.12)

                                                // Mini barra superior
                                                Rectangle {
                                                    anchors.top: parent.top
                                                    anchors.topMargin: 6
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: parent.width - 16
                                                    height: 7
                                                    radius: 3.5
                                                    color: modelData.card
                                                }
                                                // Mini tarjetas centrales
                                                Row {
                                                    anchors.centerIn: parent
                                                    anchors.verticalCenterOffset: 2
                                                    spacing: 5
                                                    Rectangle { width: 42; height: 26; radius: 6; color: modelData.card }
                                                    Rectangle { width: 28; height: 26; radius: 6; color: modelData.acc; opacity: 0.85 }
                                                }
                                                // Mini dock inferior
                                                Rectangle {
                                                    anchors.bottom: parent.bottom
                                                    anchors.bottomMargin: 5
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 44
                                                    height: 6
                                                    radius: 3
                                                    color: modelData.acc
                                                }
                                            }

                                            Row {
                                                width: parent.width
                                                Column {
                                                    width: parent.width - 16
                                                    Text {
                                                        text: modelData.title
                                                        color: Theme.textPrimary
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                    }
                                                    Text {
                                                        text: modelData.desc
                                                        color: Theme.textMuted
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: 9
                                                    }
                                                }
                                                Rectangle {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 12
                                                    height: 12
                                                    radius: 6
                                                    color: isSel ? Theme.accent : "transparent"
                                                    border.width: 1.5
                                                    border.color: isSel ? Theme.accent : Theme.textMuted
                                                }
                                            }
                                        }
                                        HoverHandler { id: stHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.oledBlack = modelData.oled;
                                                Theme.glassOpacity = modelData.op;
                                                Theme.setColorScheme(modelData.id);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 1. APARIENCIA (CON SUBTABS ESTILO NOCTALIA)
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "appearance"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰏘  Apariencia"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            // Subtabs Tema / Interfaz / Movimiento / Bordes
                            Row {
                                spacing: 8
                                Repeater {
                                    model: [
                                        { id: "theme",   label: "Tema" },
                                        { id: "ui",      label: "Interfaz" },
                                        { id: "motion",  label: "Movimiento" },
                                        { id: "borders", label: "Bordes y Efectos" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: settingsWin.appearanceSubTab === modelData.id
                                        height: 30
                                        width: stLbl.implicitWidth + 24
                                        radius: 10
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            id: stLbl
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWin.appearanceSubTab = modelData.id
                                        }
                                    }
                                }
                            }

                            // Subtab: Tema
                            Column {
                                visible: settingsWin.appearanceSubTab === "theme"
                                width: parent.width
                                spacing: 12

                                Rectangle {
                                    width: parent.width
                                    height: 60
                                    radius: 16
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 14
                                        Column {
                                            anchors.left: parent.left
                                            anchors.right: syncBtn.left
                                            anchors.rightMargin: 12
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 2
                                            Text {
                                                text: "Sincronizar Paleta desde Fondo de Pantalla"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                            Text {
                                                width: parent.width
                                                text: "Aplica Material-You a Quickshell, Dolphin, GTK, Kitty y Labwc"
                                                color: Theme.textMuted
                                                font.family: Theme.fontSans
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                        }
                                        Rectangle {
                                            id: syncBtn
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: syncLbl.implicitWidth + 22
                                            height: 32
                                            radius: 14
                                            color: Theme.accent
                                            Text {
                                                id: syncLbl
                                                anchors.centerIn: parent
                                                text: "󰚰  Sincronizar"
                                                color: "#090d16"
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.customBarColor = "";
                                                    Theme.customDockColor = "";
                                                    Theme.applyWallpaper(Theme.currentWallpaper);
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰌁"
                                    titleText: "Negro Puro (OLED)"
                                    subtitleText: "Ajusta las superficies oscuras a negro puro (#000000) para evitar bandas"
                                    checked: Theme.oledBlack
                                    onToggled: function(nv) {
                                        Theme.oledBlack = nv;
                                        if (nv) {
                                            Theme.surfaceBase = "#000000";
                                        } else {
                                            Theme.applyWallpaper(Theme.currentWallpaper);
                                        }
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Paletas Predefinidas"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }

                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { name: "Shadow",   bg: "#0e1017", acc: "#38bdf8", accL: "#bae6fd" },
                                            { name: "Graphite", bg: "#14161c", acc: "#a1a1aa", accL: "#f4f4f5" },
                                            { name: "Aurora",   bg: "#0e1921", acc: "#34d399", accL: "#a7f3d0" },
                                            { name: "Midnight", bg: "#140f24", acc: "#a855f7", accL: "#e9d5ff" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: (parent.width - 30) / 4
                                            height: 52
                                            radius: 14
                                            color: modelData.bg
                                            border.width: Theme.surfaceBase.toString() === Qt.color(modelData.bg).toString() ? 2 : 1
                                            border.color: Theme.surfaceBase.toString() === Qt.color(modelData.bg).toString() ? modelData.acc : Theme.borderSubtle
                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 8
                                                Rectangle { width: 14; height: 14; radius: 7; color: modelData.acc }
                                                Text {
                                                    text: modelData.name
                                                    color: "#f8fafc"
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.oledBlack = false;
                                                    Theme.surfaceBase = modelData.bg;
                                                    Theme.accent = modelData.acc;
                                                    Theme.accentLight = modelData.accL;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }

                                // Inspector de Paleta en vivo (como Noctalia Palette Inspector)
                                Text {
                                    visible: settingsWin.advancedMode
                                    text: "Inspector de Paleta Activa"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }

                                Row {
                                    visible: settingsWin.advancedMode
                                    width: parent.width
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { name: "Base",    col: Theme.surfaceBase.toString() },
                                            { name: "Accent",  col: Theme.accent.toString() },
                                            { name: "Light",   col: Theme.accentLight.toString() },
                                            { name: "Text",    col: Theme.textPrimary.toString() },
                                            { name: "Muted",   col: Theme.textMuted.toString() }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: (parent.width - 32) / 5
                                            height: 52
                                            radius: 12
                                            color: Theme.cardBg
                                            border.width: 1
                                            border.color: Theme.borderSubtle
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: 3
                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 24
                                                    height: 14
                                                    radius: 4
                                                    color: modelData.col
                                                    border.width: 1
                                                    border.color: Qt.rgba(1, 1, 1, 0.25)
                                                }
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.name + " " + modelData.col
                                                    color: Theme.textSecondary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 8
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Subtab: Interfaz
                            Column {
                                visible: settingsWin.appearanceSubTab === "ui"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Transparencia / Opacidad de Cristal (" + Math.round(Theme.glassOpacity * 100) + "%)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰃟"
                                    minValue: 25
                                    maxValue: 96
                                    value: Math.round(Theme.glassOpacity * 100)
                                    onMoved: function(nv) {
                                        Theme.glassOpacity = nv / 100.0;
                                        Theme.settingsChanged();
                                    }
                                }

                                Item {
                                    width: parent.width; height: 24
                                    Text {
                                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                        text: "Color de Acento Principal (Botones y Selección)"
                                        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true
                                    }
                                    Row {
                                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                        Rectangle {
                                            width: 82; height: 24; radius: 8; color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                                            TextInput {
                                                id: hexAccIn; anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                                verticalAlignment: TextInput.AlignVCenter; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10
                                                text: Theme.accent.toString().toUpperCase()
                                                onAccepted: { if (/^#[0-9A-Fa-f]{6}$/.test(text.trim())) { Theme.accent = text.trim(); Theme.accentLight = Qt.lighter(text.trim(), 1.35); Theme.settingsChanged(); } }
                                            }
                                        }
                                        Rectangle {
                                            height: 24; width: cwAccLbl.implicitWidth + 18; radius: 8; color: Theme.accentSoft; border.width: 1; border.color: Theme.accent
                                            Text { id: cwAccLbl; anchors.centerIn: parent; text: "🎨 Círculo"; color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: settingsWin.openColorWheel("accent", Theme.accent.toString()) }
                                        }
                                        Rectangle {
                                            height: 24; width: 48; radius: 8; color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "Usar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { const t = hexAccIn.text.trim(); if (/^#[0-9A-Fa-f]{6}$/.test(t)) { Theme.accent = t; Theme.accentLight = Qt.lighter(t, 1.35); Theme.settingsChanged(); } } }
                                        }
                                    }
                                }
                                Flow {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { c: "#38bdf8", l: "#bae6fd" }, { c: "#0ea5e9", l: "#7dd3fc" },
                                            { c: "#3b82f6", l: "#93c5fd" }, { c: "#6366f1", l: "#c7d2fe" },
                                            { c: "#8b5cf6", l: "#ddd6fe" }, { c: "#a855f7", l: "#e9d5ff" },
                                            { c: "#d946ef", l: "#f5d0fe" }, { c: "#ec4899", l: "#fbcfe8" },
                                            { c: "#f43f5e", l: "#fecdd3" }, { c: "#ef4444", l: "#fca5a5" },
                                            { c: "#f97316", l: "#fed7aa" }, { c: "#f59e0b", l: "#fde68a" },
                                            { c: "#facc15", l: "#fef08a" }, { c: "#84cc16", l: "#d9f99d" },
                                            { c: "#22c55e", l: "#bbf7d0" }, { c: "#34d399", l: "#a7f3d0" },
                                            { c: "#14b8a6", l: "#99f6e4" }, { c: "#f7f2e6", l: "#ffffff" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.accent.toString() === Qt.color(modelData.c).toString()
                                            width: 30; height: 30; radius: 15
                                            color: modelData.c
                                            border.width: act ? 3 : 1
                                            border.color: act ? "#ffffff" : Qt.rgba(1, 1, 1, 0.25)
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.accent = modelData.c;
                                                    Theme.accentLight = modelData.l;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle { width: parent.width; height: 1; color: Theme.borderSubtle }

                                Item {
                                    width: parent.width; height: 24
                                    Text {
                                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                        text: "Color de los Menús y Ventanas"
                                        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true
                                    }
                                    Row {
                                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                        Rectangle {
                                            width: 82; height: 24; radius: 8; color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                                            TextInput {
                                                id: hexMenuIn; anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                                verticalAlignment: TextInput.AlignVCenter; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10
                                                text: Theme.surfaceBase.toString().toUpperCase()
                                                onAccepted: { if (/^#[0-9A-Fa-f]{6}$/.test(text.trim())) { Theme.surfaceBase = text.trim(); Theme.settingsChanged(); } }
                                            }
                                        }
                                        Rectangle {
                                            height: 24; width: cwMenuLbl.implicitWidth + 18; radius: 8; color: Theme.accentSoft; border.width: 1; border.color: Theme.accent
                                            Text { id: cwMenuLbl; anchors.centerIn: parent; text: "🎨 Círculo"; color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: settingsWin.openColorWheel("menu", Theme.surfaceBase.toString()) }
                                        }
                                        Rectangle {
                                            height: 24; width: 48; radius: 8; color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "Usar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { const t = hexMenuIn.text.trim(); if (/^#[0-9A-Fa-f]{6}$/.test(t)) { Theme.surfaceBase = t; Theme.settingsChanged(); } } }
                                        }
                                    }
                                }
                                Flow {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { c: "#090a0e", n: "Obsidiana" },
                                            { c: "#18181b", n: "Zinc" },
                                            { c: "#1e293b", n: "Pizarra" },
                                            { c: "#172554", n: "Azul Marino" },
                                            { c: "#1e1b4b", n: "Índigo" },
                                            { c: "#3b0764", n: "Púrpura" },
                                            { c: "#4a044e", n: "Ciruela" },
                                            { c: "#4c0519", n: "Burdeos" },
                                            { c: "#431407", n: "Ámbar" },
                                            { c: "#064e3b", n: "Esmeralda" },
                                            { c: "#134e4a", n: "Petróleo" },
                                            { c: "#27272a", n: "Grafito" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.surfaceBase.toString() === Qt.color(modelData.c).toString()
                                            width: 30; height: 30; radius: 10
                                            color: modelData.c
                                            border.width: act ? 2.5 : 1
                                            border.color: act ? Theme.accent : Qt.rgba(1, 1, 1, 0.28)
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.surfaceBase = modelData.c;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle { width: parent.width; height: 1; color: Theme.borderSubtle }

                                Item {
                                    width: parent.width; height: 24
                                    Text {
                                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                        text: "Color de la Barra (Independiente)"
                                        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true
                                    }
                                    Row {
                                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                        Rectangle {
                                            width: 78; height: 22; radius: 8; color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                                            TextInput {
                                                id: hexBarIn; anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                                                verticalAlignment: TextInput.AlignVCenter; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10
                                                text: (Theme.customBarColor || Theme.surfaceBase.toString()).toUpperCase()
                                                onAccepted: { if (/^#[0-9A-Fa-f]{6}$/.test(text.trim())) { Theme.customBarColor = text.trim(); Theme.settingsChanged(); } }
                                            }
                                        }
                                        Rectangle {
                                            height: 22; width: 42; radius: 8; color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "Usar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { const t = hexBarIn.text.trim(); if (/^#[0-9A-Fa-f]{6}$/.test(t)) { Theme.customBarColor = t; Theme.settingsChanged(); } } }
                                        }
                                        Rectangle {
                                            height: 22; width: cwBarLbl.implicitWidth + 14; radius: 8; color: Theme.accentSoft; border.width: 1; border.color: Theme.accent
                                            Text { id: cwBarLbl; anchors.centerIn: parent; text: "🎨"; color: Theme.accentLight; font.pixelSize: 11 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: settingsWin.openColorWheel("bar", (Theme.customBarColor || Theme.surfaceBase.toString())) }
                                        }
                                        Rectangle {
                                            height: 22; width: autoBarLbl.implicitWidth + 14; radius: 8
                                            color: Theme.customBarColor === "" ? Theme.accent : Theme.cardBg
                                            border.width: 1; border.color: Theme.borderSubtle
                                            Text { id: autoBarLbl; anchors.centerIn: parent; text: "Auto"; color: Theme.customBarColor === "" ? "#090d16" : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.customBarColor = ""; Theme.settingsChanged(); } }
                                        }
                                    }
                                }
                                Flow {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            "#090a0e", "#18181b", "#1e293b", "#172554", "#1e1b4b", "#3b0764",
                                            "#4a044e", "#4c0519", "#431407", "#064e3b", "#134e4a", "#27272a"
                                        ]
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool act: Theme.customBarColor !== "" && Qt.color(Theme.customBarColor).toString() === Qt.color(modelData).toString()
                                            width: 30; height: 30; radius: 10
                                            color: modelData
                                            border.width: act ? 2.5 : 1
                                            border.color: act ? Theme.accent : Qt.rgba(1, 1, 1, 0.28)
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: { Theme.customBarColor = modelData; Theme.settingsChanged(); }
                                            }
                                        }
                                    }
                                }

                                Item {
                                    width: parent.width; height: 24
                                    Text {
                                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                        text: "Color del Dock (Independiente)"
                                        color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true
                                    }
                                    Row {
                                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                        Rectangle {
                                            height: 22; width: 28; radius: 8; color: Theme.accentSoft; border.width: 1; border.color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "🎨"; font.pixelSize: 11 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: settingsWin.openColorWheel("dock", (Theme.customDockColor || Theme.surfaceBase.toString())) }
                                        }
                                        Rectangle {
                                            height: 22; width: autoDockLbl.implicitWidth + 16; radius: 8
                                            color: Theme.customDockColor === "" ? Theme.accent : Theme.cardBg
                                            border.width: 1; border.color: Theme.borderSubtle
                                            Text { id: autoDockLbl; anchors.centerIn: parent; text: "Auto (Igual al menú)"; color: Theme.customDockColor === "" ? "#090d16" : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.customDockColor = ""; Theme.settingsChanged(); } }
                                        }
                                    }
                                }
                                Flow {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            "#090a0e", "#18181b", "#1e293b", "#172554", "#1e1b4b", "#3b0764",
                                            "#4a044e", "#4c0519", "#431407", "#064e3b", "#134e4a", "#27272a"
                                        ]
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool act: Theme.customDockColor !== "" && Qt.color(Theme.customDockColor).toString() === Qt.color(modelData).toString()
                                            width: 30; height: 30; radius: 10
                                            color: modelData
                                            border.width: act ? 2.5 : 1
                                            border.color: act ? Theme.accent : Qt.rgba(1, 1, 1, 0.28)
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: { Theme.customDockColor = modelData; Theme.settingsChanged(); }
                                            }
                                        }
                                    }
                                }
                            }

                            // Subtab: Movimiento
                            Column {
                                visible: settingsWin.appearanceSubTab === "motion"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Velocidad de Animaciones del Shell"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { sc: 0.0, label: "Desactivado" },
                                            { sc: 0.6, label: "Rápido" },
                                            { sc: 1.0, label: "Normal" },
                                            { sc: 1.4, label: "Suave" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Math.abs(Theme.animScale - modelData.sc) < 0.05
                                            width: (parent.width - 30) / 4
                                            height: 36
                                            radius: 12
                                            color: act ? Theme.accent : Theme.cardBg
                                            border.width: 1
                                            border.color: act ? "transparent" : Theme.borderSubtle
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: act ? "#090d16" : Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.animScale = modelData.sc;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Subtab: Bordes y Efectos
                            Column {
                                visible: settingsWin.appearanceSubTab === "borders"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Redondeo de Menús y Paneles (" + Theme.menuRadius + "px)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰘞"
                                    minValue: 10
                                    maxValue: 32
                                    value: Theme.menuRadius
                                    onMoved: function(nv) {
                                        Theme.menuRadius = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Redondeo de Ventanas del Compositor Labwc (" + Theme.cornerRadius + "px)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { rad: 6,  label: "Recto (6px)" },
                                            { rad: 14, label: "Moderno (14px)" },
                                            { rad: 20, label: "Suave (20px)" },
                                            { rad: 26, label: "Extra (26px)" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.cornerRadius === modelData.rad
                                            width: (parent.width - 30) / 4
                                            height: 36
                                            radius: 12
                                            color: act ? Theme.accent : Theme.cardBg
                                            border.width: 1
                                            border.color: act ? "transparent" : Theme.borderSubtle
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: act ? "#090d16" : Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWin.applyLabwcRadius(modelData.rad)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 2. FONDO DE PANTALLA
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "wallpaper"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰸉  Fondo de Pantalla"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            // Selector de Estilo del Visualizador (Carrusel 3D / Hexágonos / Carrusel Pequeño)
                            Rectangle {
                                width: parent.width
                                height: 82
                                radius: 16
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 8

                                    Text {
                                        text: "󰋩  Estilo del Visualizador de Wallpapers"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    Row {
                                        width: parent.width
                                        spacing: 8
                                        Repeater {
                                            model: [
                                                { id: "carousel", label: "󰆤  Carrusel 3D" },
                                                { id: "hexagon",  label: "󰆥  Hexágonos" },
                                                { id: "compact",  label: "󰕬  Carrusel Pequeño" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool act: Theme.wallpaperViewerStyle === modelData.id
                                                width: (parent.width - 16) / 3
                                                height: 30
                                                radius: 15
                                                color: act ? Theme.accent : (wvHov.hovered ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(1, 1, 1, 0.04))
                                                border.width: 1
                                                border.color: act ? Theme.accent : Theme.borderSubtle
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: act ? "#090d16" : Theme.textPrimary
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }
                                                HoverHandler { id: wvHov }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Theme.wallpaperViewerStyle = modelData.id;
                                                        Theme.settingsChanged();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Selector rápido de Esquema de Color / Tono
                            Rectangle {
                                width: parent.width
                                height: 118
                                radius: 16
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 10

                                    Row {
                                        width: parent.width
                                        Text {
                                            text: "󰏘  Esquema de generación de colores"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        Item { width: 12; height: 1 }
                                        Text {
                                            text: "Actual: " + settingsWin.colorSchemeLabel(Theme.colorScheme)
                                            color: Theme.accentLight
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }

                                    Flow {
                                        width: parent.width
                                        spacing: 6

                                        Repeater {
                                            model: settingsWin.colorSchemes
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool isSel: Theme.colorScheme === modelData.id
                                                width: schChipLbl.implicitWidth + 20
                                                height: 28
                                                radius: 14
                                                color: isSel ? Theme.accent : (schChipHov.hovered ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(1, 1, 1, 0.04))
                                                border.width: 1
                                                border.color: isSel ? Theme.accent : Theme.borderSubtle

                                                Text {
                                                    id: schChipLbl
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: isSel ? "#090d16" : Theme.textPrimary
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                    font.weight: isSel ? Font.Bold : Font.Medium
                                                }
                                                HoverHandler { id: schChipHov }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Theme.setColorScheme(modelData.id)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 140
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle
                                clip: true

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 16

                                    Rectangle {
                                        width: 196
                                        height: parent.height
                                        radius: 12
                                        color: "#090d16"
                                        clip: true
                                        Image {
                                            anchors.fill: parent
                                            source: !Theme.isVideoFile(Theme.currentWallpaper) ? ("file://" + Theme.currentWallpaper) : ""
                                            fillMode: Image.PreserveAspectCrop
                                        }
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 212
                                        spacing: 8

                                        Text {
                                            text: Theme.cleanWallName(Theme.currentWallpaper) || "Wallpaper Activo"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 14
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            width: parent.width
                                            text: Theme.currentWallpaper
                                            color: Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            elide: Text.ElideMiddle
                                        }

                                        Row {
                                            spacing: 8
                                            Rectangle {
                                                width: hubWBtn.implicitWidth + 22
                                                height: 32
                                                radius: 14
                                                color: Theme.accent
                                                Text {
                                                    id: hubWBtn
                                                    anchors.centerIn: parent
                                                    text: "Abrir Galería y Carrusel"
                                                    color: "#090d16"
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Theme.settingsOpen = false;
                                                        Theme.hubInitialTab = "wallpapers";
                                                        Theme.hubOpen = true;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 64
                                radius: 16
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle
                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    Column {
                                        anchors.left: parent.left
                                        anchors.right: wallFolderBtns.left
                                        anchors.rightMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 2
                                        Text {
                                            text: "Carpeta de Wallpapers (Fotos y Videos)"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        Text {
                                            width: parent.width
                                            text: Theme.wallpaperFolder
                                            color: Theme.accentLight
                                            font.family: Theme.fontMono
                                            font.pixelSize: 10
                                            elide: Text.ElideMiddle
                                        }
                                    }
                                    Row {
                                        id: wallFolderBtns
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8

                                        Rectangle {
                                            width: pickLbl.implicitWidth + 20
                                            height: 32
                                            radius: 14
                                            color: Theme.accent
                                            Text {
                                                id: pickLbl
                                                anchors.centerIn: parent
                                                text: "󰉋  Elegir"
                                                color: "#090d16"
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Theme.openFolderPicker()
                                            }
                                        }

                                        Rectangle {
                                            width: dolLbl.implicitWidth + 20
                                            height: 32
                                            radius: 14
                                            color: Qt.rgba(1, 1, 1, 0.09)
                                            Text {
                                                id: dolLbl
                                                anchors.centerIn: parent
                                                text: "Abrir Dolphin"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Quickshell.execDetached(["env", "QT_QPA_PLATFORMTHEME=kde", "QT_STYLE_OVERRIDE=Breeze", "dolphin", Theme.wallpaperFolder])
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 3. ESCRITORIO
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "desktop"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰍹  Escritorio y Esquinas de Pantalla"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            SettingToggleCard {
                                iconGlyph: "󰥔"
                                titleText: "Reloj Flotante en Escritorio"
                                subtitleText: "Muestra la hora y fecha directamente sobre el fondo de pantalla"
                                checked: Theme.desktopClockEnabled
                                onToggled: function(nv) {
                                    Theme.desktopClockEnabled = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            SettingToggleCard {
                                iconGlyph: "󰘞"
                                titleText: "Esquinas Redondeadas de Pantalla"
                                subtitleText: Theme.screenCornersEnabled ? ("Radio activo: " + Theme.screenCornerRadius + "px en las 4 esquinas") : "Esquinas rectas estándar"
                                checked: Theme.screenCornersEnabled
                                onToggled: function(nv) {
                                    Theme.screenCornersEnabled = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Text {
                                visible: Theme.screenCornersEnabled
                                text: "Tamaño de Esquina de Pantalla (" + Theme.screenCornerRadius + "px)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                visible: Theme.screenCornersEnabled
                                width: parent.width
                                iconGlyph: "󰘞"
                                minValue: 8
                                maxValue: 40
                                value: Theme.screenCornerRadius
                                onMoved: function(nv) {
                                    Theme.screenCornerRadius = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                Repeater {
                                    model: [
                                        { label: "󰏘  Abrir Pizarra Pro", act: "draw" },
                                        { label: "󰎞  Abrir Notas Rápidas", act: "notes" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: (parent.width - 10) / 2
                                        height: 44
                                        radius: 14
                                        color: Theme.cardBg
                                        border.width: 1
                                        border.color: Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.settingsOpen = false;
                                                Theme.leftDrawerTab = modelData.act;
                                                Theme.leftDrawerOpen = true;
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 4. LOCK SCREEN E INACTIVIDAD (ESTILO NOCTALIA)
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "lock"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰌾  Lock Screen"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Flow {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [
                                        { id: "general", label: "General" },
                                        { id: "auth",    label: "Autenticación" },
                                        { id: "bg",      label: "Fondo y Desenfoque" },
                                        { id: "widgets", label: "Widgets y Reloj" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: settingsWin.lockSubTab === modelData.id
                                        height: 30
                                        width: ltLbl.implicitWidth + 20
                                        radius: 10
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            id: ltLbl
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWin.lockSubTab = modelData.id
                                        }
                                    }
                                }
                            }

                            // Lock -> General
                            Column {
                                visible: settingsWin.lockSubTab === "general"
                                width: parent.width
                                spacing: 12

                                SettingToggleCard {
                                    iconGlyph: "󰤄"
                                    titleText: "Bloquear antes de suspender"
                                    subtitleText: "Bloquea la sesión automáticamente antes de suspender el sistema"
                                    checked: Theme.lockBeforeSleep
                                    onToggled: function(nv) {
                                        Theme.lockBeforeSleep = nv;
                                        settingsWin.applyIdleConfig();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰂛"
                                    titleText: "Do Not Disturb al bloquear"
                                    subtitleText: "Silencia notificaciones emergentes mientras la pantalla está bloqueada"
                                    checked: Theme.lockDnd
                                    onToggled: function(nv) {
                                        Theme.lockDnd = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Grace Period (" + Theme.lockGraceSec + "s)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰔚"
                                    minValue: 0
                                    maxValue: 30
                                    value: Theme.lockGraceSec
                                    onMoved: function(nv) {
                                        Theme.lockGraceSec = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                // Bloquear al iniciar sesión
                                Item {
                                    width: parent.width
                                    height: 30
                                    Text {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Bloquear pantalla al iniciar sesión"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 44; height: 24; radius: 12
                                        color: Theme.lockOnBoot ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                                        Behavior on color { ColorAnimation { duration: 160 } }
                                        Rectangle {
                                            y: 3
                                            x: Theme.lockOnBoot ? 23 : 3
                                            width: 18; height: 18; radius: 9
                                            color: Theme.lockOnBoot ? "#090d16" : "#ffffff"
                                            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.lockOnBoot = !Theme.lockOnBoot;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }

                                Text {
                                    text: "Bloquear pantalla tras inactividad (" + (Theme.idleLockMin === 0 ? "Nunca" : Theme.idleLockMin + " min") + ")"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰌾"
                                    minValue: 0
                                    maxValue: 30
                                    value: Theme.idleLockMin
                                    onMoved: function(nv) {
                                        Theme.idleLockMin = nv;
                                        settingsWin.applyIdleConfig();
                                    }
                                }

                                Row {
                                    width: parent.width
                                    spacing: 6
                                    Repeater {
                                        model: [
                                            { m: 0,  label: "Nunca" },
                                            { m: 2,  label: "2 min" },
                                            { m: 5,  label: "5 min" },
                                            { m: 10, label: "10 min" },
                                            { m: 15, label: "15 min" },
                                            { m: 30, label: "30 min" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.idleLockMin === modelData.m
                                            width: idlLbl.implicitWidth + 16
                                            height: 26
                                            radius: 13
                                            color: act ? Theme.accent : (idlHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                                            border.width: 1
                                            border.color: act ? Theme.accentLight : Theme.borderSubtle
                                            Text {
                                                id: idlLbl
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: act ? "#090d16" : Theme.textSecondary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                            HoverHandler { id: idlHov }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.idleLockMin = modelData.m;
                                                    settingsWin.applyIdleConfig();
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    text: "Apagar pantalla tras inactividad (" + (Theme.idleScreenOffMin === 0 ? "Nunca" : Theme.idleScreenOffMin + " min") + ")"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰶐"
                                    minValue: 0
                                    maxValue: 30
                                    value: Theme.idleScreenOffMin
                                    onMoved: function(nv) {
                                        Theme.idleScreenOffMin = nv;
                                        settingsWin.applyIdleConfig();
                                    }
                                }

                                Text {
                                    text: "Suspender equipo tras inactividad (" + (Theme.idleSleepMin === 0 ? "Nunca" : Theme.idleSleepMin + " min") + ")"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰤄"
                                    minValue: 0
                                    maxValue: 60
                                    value: Theme.idleSleepMin
                                    onMoved: function(nv) {
                                        Theme.idleSleepMin = nv;
                                        settingsWin.applyIdleConfig();
                                    }
                                }

                                Row {
                                    spacing: 10

                                    Rectangle {
                                        width: testLkTxt.implicitWidth + 28
                                        height: 36
                                        radius: 14
                                        color: Theme.accent
                                        Text {
                                            id: testLkTxt
                                            anchors.centerIn: parent
                                            text: "󰌾  Bloquear Ahora"
                                            color: "#090d16"
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.settingsOpen = false;
                                                Theme.locked = true;
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: edLkGenTxt.implicitWidth + 26
                                        height: 36
                                        radius: 14
                                        color: Theme.accentSoft
                                        border.width: 1
                                        border.color: Theme.accent
                                        Text {
                                            id: edLkGenTxt
                                            anchors.centerIn: parent
                                            text: "󰏫  Editar Bloqueo (Mover / Añadir / Quitar)"
                                            color: Theme.accentLight
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.settingsOpen = false;
                                                Theme.lockEditMode = true;
                                            }
                                        }
                                    }
                                }
                            }

                            // Lock -> Autenticación
                            Column {
                                visible: settingsWin.lockSubTab === "auth"
                                width: parent.width
                                spacing: 12

                                Rectangle {
                                    width: parent.width
                                    height: 56
                                    radius: 14
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        Text {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "󰈷  Autenticación PAM activa (aphelio-lock)"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        Text {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Verificada"
                                            color: "#34d399"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }

                                Rectangle {
                                    width: chgPwdTxt.implicitWidth + 26
                                    height: 38
                                    radius: 14
                                    color: Theme.accent
                                    Text {
                                        id: chgPwdTxt
                                        anchors.centerIn: parent
                                        text: "󰌆  Cambiar Contraseña de Usuario"
                                        color: "#090d16"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Theme.settingsOpen = false;
                                            Quickshell.execDetached(["kitty", "-e", "bash", "-c", "passwd; echo ''; read -p 'Presiona Enter para cerrar...'"]);
                                        }
                                    }
                                }
                            }

                            // Lock -> Fondo y Desenfoque
                            Column {
                                visible: settingsWin.lockSubTab === "bg"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Intensidad del desenfoque (" + Math.round(Theme.lockBlurIntensity * 100) + "%)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰃟"
                                    minValue: 0
                                    maxValue: 100
                                    value: Math.round(Theme.lockBlurIntensity * 100)
                                    onMoved: function(nv) {
                                        Theme.lockBlurIntensity = nv / 100.0;
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Intensidad del tinte (" + Math.round(Theme.lockTintIntensity * 100) + "%)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰏘"
                                    minValue: 0
                                    maxValue: 90
                                    value: Math.round(Theme.lockTintIntensity * 100)
                                    onMoved: function(nv) {
                                        Theme.lockTintIntensity = nv / 100.0;
                                        Theme.settingsChanged();
                                    }
                                }
                            }

                            // Lock -> Widgets y Reloj
                            Column {
                                visible: settingsWin.lockSubTab === "widgets"
                                width: parent.width
                                spacing: 12

                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Rectangle {
                                        width: edLkWdgTxt.implicitWidth + 26; height: 36; radius: 14
                                        color: Theme.accent
                                        Text {
                                            id: edLkWdgTxt; anchors.centerIn: parent
                                            text: "󰏫  Editar Pantalla de Bloqueo en Vivo"
                                            color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: { Theme.settingsOpen = false; Theme.lockEditMode = true; }
                                        }
                                    }
                                    Rectangle {
                                        width: rstLkWdgTxt.implicitWidth + 22; height: 36; radius: 14
                                        color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                                        Text {
                                            id: rstLkWdgTxt; anchors.centerIn: parent
                                            text: "󰑙  Restablecer Posiciones"
                                            color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true
                                        }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Theme.resetLockLayout() }
                                    }
                                }

                                Text {
                                    text: "Estilo del Reloj"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }

                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { id: "bold",    label: "17:22", fam: Theme.fontSans, title: "Grande Bold" },
                                            { id: "mono",    label: "17:22", fam: Theme.fontMono, title: "Nerd Mono" },
                                            { id: "minimal", label: "17:22", fam: Theme.fontSans, title: "Minimalista" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.lockClockStyle === modelData.id
                                            width: (parent.width - 20) / 3
                                            height: 74
                                            radius: 14
                                            color: act ? Theme.accentSoft : Theme.cardBg
                                            border.width: act ? 2 : 1
                                            border.color: act ? Theme.accent : Theme.borderSubtle
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: 2
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.label
                                                    color: Theme.textPrimary
                                                    font.family: modelData.fam
                                                    font.pixelSize: modelData.id === "minimal" ? 18 : 24
                                                    font.bold: modelData.id !== "minimal"
                                                }
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.title
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 10
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.lockClockStyle = modelData.id;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰥔"
                                    titleText: "Reloj Formato 24 Horas"
                                    subtitleText: Theme.lockClock24h ? "Formato 24h (17:22)" : "Formato 12h (05:22)"
                                    checked: Theme.lockClock24h
                                    onToggled: function(nv) {
                                        Theme.lockClock24h = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰏘"
                                    titleText: "Colorear Reloj con Acento del Tema"
                                    subtitleText: "Usa el color principal del wallpaper en el reloj de bloqueo"
                                    checked: Theme.lockClockAccent
                                    onToggled: function(nv) {
                                        Theme.lockClockAccent = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰔚"
                                    titleText: "Mostrar Segundos en el Reloj"
                                    subtitleText: "Muestra los segundos junto a la hora en la tarjeta central"
                                    checked: Theme.lockShowSeconds
                                    onToggled: function(nv) {
                                        Theme.lockShowSeconds = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰥔"
                                    titleText: "Mostrar Reloj"
                                    subtitleText: "Activa o quita el reloj de la pantalla de bloqueo"
                                    checked: Theme.lockShowClock
                                    onToggled: function(nv) { Theme.lockShowClock = nv; Theme.settingsChanged(); }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰐪"
                                    titleText: "Mostrar Pill Superior de Estado"
                                    subtitleText: "Muestra la barra superior con batería y estado de sesión"
                                    checked: Theme.lockShowTopPill
                                    onToggled: function(nv) { Theme.lockShowTopPill = nv; Theme.settingsChanged(); }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰍛"
                                    titleText: "Mostrar Tarjeta de Sistema (CPU/RAM)"
                                    subtitleText: "Tarjeta izquierda con temperatura, CPU, RAM y paleta"
                                    checked: Theme.lockShowTelemetry
                                    onToggled: function(nv) { Theme.lockShowTelemetry = nv; Theme.settingsChanged(); }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰎈"
                                    titleText: "Mostrar Reproductor Media"
                                    subtitleText: "Controles MPRIS en vivo en la pantalla de bloqueo"
                                    checked: Theme.lockShowMedia
                                    onToggled: function(nv) { Theme.lockShowMedia = nv; Theme.settingsChanged(); }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰐥"
                                    titleText: "Mostrar Botones de Energía"
                                    subtitleText: "Accesos rápidos de suspender, reiniciar y apagar"
                                    checked: Theme.lockShowPower
                                    onToggled: function(nv) { Theme.lockShowPower = nv; Theme.settingsChanged(); }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰀄"
                                    titleText: "Mostrar Avatar de Usuario"
                                    subtitleText: "Muestra el retrato circular del usuario en el centro"
                                    checked: Theme.lockShowAvatar
                                    onToggled: function(nv) { Theme.lockShowAvatar = nv; Theme.settingsChanged(); }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰎞"
                                    titleText: "Mostrar Firma / Nota Personalizada"
                                    subtitleText: "Añade una tarjeta inferior arrastrable con tu texto propio"
                                    checked: Theme.lockShowQuote
                                    onToggled: function(nv) { Theme.lockShowQuote = nv; Theme.settingsChanged(); }
                                }

                                Rectangle {
                                    visible: Theme.lockShowQuote
                                    width: parent.width; height: 40; radius: 12
                                    color: Qt.rgba(0, 0, 0, 0.28); border.width: 1; border.color: Theme.borderSubtle
                                    TextInput {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                                        verticalAlignment: Text.AlignVCenter
                                        text: Theme.lockCustomText
                                        color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; clip: true
                                        onEditingFinished: { Theme.lockCustomText = text; Theme.settingsChanged(); }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 5. DOCK (ESTILO NOCTALIA COMPLETO)
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "dock"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󱗼  Dock"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            // Subtabs estilo Noctalia: General | Comportamiento | Disposición | Forma | Efectos | Enfoque
                            Flow {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [
                                        { id: "general",  label: "General" },
                                        { id: "behavior", label: "Comportamiento" },
                                        { id: "layout",   label: "Disposición" },
                                        { id: "shape",    label: "Forma" },
                                        { id: "effects",  label: "Efectos" },
                                        { id: "focus",    label: "Estilo de enfoque" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: settingsWin.dockSubTab === modelData.id
                                        height: 30
                                        width: dtLbl.implicitWidth + 20
                                        radius: 10
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            id: dtLbl
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWin.dockSubTab = modelData.id
                                        }
                                    }
                                }
                            }

                            // Dock -> General
                            Column {
                                visible: settingsWin.dockSubTab === "general"
                                width: parent.width
                                spacing: 12

                                SettingToggleCard {
                                    iconGlyph: "󱗼"
                                    titleText: "Activado"
                                    subtitleText: "Mostrar u ocultar el dock inferior"
                                    checked: Theme.dockEnabled
                                    onToggled: function(nv) {
                                        Theme.dockEnabled = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰀻"
                                    titleText: "Botón de Aplicaciones"
                                    subtitleText: "Mostrar el acceso directo al lanzador en el dock"
                                    checked: Theme.dockShowLauncher
                                    onToggled: function(nv) {
                                        Theme.dockShowLauncher = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰐃"
                                    titleText: "Aplicaciones Fijadas (Predeterminadas)"
                                    subtitleText: Theme.dockShowPinned ? "Mostrando apps fijadas + programas abiertos" : "Solo programas abiertos actualmente"
                                    checked: Theme.dockShowPinned
                                    onToggled: function(nv) {
                                        Theme.dockShowPinned = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Column {
                                    visible: Theme.dockShowPinned
                                    width: parent.width
                                    spacing: 10

                                    Item {
                                        width: parent.width
                                        height: 30
                                        Text {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Programas fijados (" + (Array.isArray(Theme.dockPinnedApps) ? Theme.dockPinnedApps.length : 0) + ")"
                                            color: Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                        }
                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 28
                                            width: addDockBtnLbl.implicitWidth + 20
                                            radius: 9
                                            color: settingsWin.dockAppPickerOpen ? Theme.accentSoft : Theme.accent
                                            border.width: 1
                                            border.color: settingsWin.dockAppPickerOpen ? Theme.accent : "transparent"
                                            Text {
                                                id: addDockBtnLbl
                                                anchors.centerIn: parent
                                                text: settingsWin.dockAppPickerOpen ? "Cerrar catálogo" : "+ Añadir programa"
                                                color: settingsWin.dockAppPickerOpen ? Theme.accentLight : "#090d16"
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: settingsWin.dockAppPickerOpen = !settingsWin.dockAppPickerOpen
                                            }
                                        }
                                    }

                                    // Catálogo buscable de TODOS los programas instalados (DesktopEntries)
                                    Rectangle {
                                        visible: settingsWin.dockAppPickerOpen
                                        width: parent.width
                                        height: 220
                                        radius: 14
                                        color: Theme.cardBg
                                        border.width: 1
                                        border.color: Theme.accent

                                        Column {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 8

                                            Rectangle {
                                                width: parent.width
                                                height: 32
                                                radius: 9
                                                color: Qt.rgba(0, 0, 0, 0.25)
                                                border.width: 1
                                                border.color: Theme.borderSubtle
                                                TextInput {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 10
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                    clip: true
                                                    onTextChanged: settingsWin.dockAppQuery = text
                                                    Text {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: "Buscar cualquier programa instalado..."
                                                        color: Theme.textMuted
                                                        font.family: Theme.fontSans
                                                        font.pixelSize: 11
                                                        visible: parent.text.length === 0
                                                    }
                                                }
                                            }

                                            Flickable {
                                                width: parent.width
                                                height: parent.height - 40
                                                contentWidth: width
                                                contentHeight: appPickGrid.implicitHeight
                                                clip: true

                                                Grid {
                                                    id: appPickGrid
                                                    width: parent.width
                                                    columns: 2
                                                    columnSpacing: 8
                                                    rowSpacing: 6
                                                    Repeater {
                                                        model: {
                                                            const q = settingsWin.dockAppQuery.trim().toLowerCase();
                                                            const list = [...DesktopEntries.applications.values];
                                                            const out = [];
                                                            for (let i = 0; i < list.length; i++) {
                                                                const a = list[i];
                                                                if (!a || a.noDisplay) continue;
                                                                const nm = String(a.name || "");
                                                                const id = String(a.id || "");
                                                                if (q && nm.toLowerCase().indexOf(q) === -1 && id.toLowerCase().indexOf(q) === -1) continue;
                                                                out.push(a);
                                                                if (out.length >= 24) break;
                                                            }
                                                            return out;
                                                        }
                                                        delegate: Rectangle {
                                                            required property var modelData
                                                            width: (appPickGrid.width - 8) / 2
                                                            height: 36
                                                            radius: 9
                                                            color: pAppH.hovered ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.03)
                                                            border.width: 1
                                                            border.color: pAppH.hovered ? Theme.accent : Theme.borderSubtle
                                                            HoverHandler { id: pAppH }
                                                            Row {
                                                                anchors.fill: parent
                                                                anchors.leftMargin: 8
                                                                anchors.rightMargin: 8
                                                                spacing: 8
                                                                IconImage { anchors.verticalCenter: parent.verticalCenter; source: Quickshell.iconPath(modelData.icon || "", "application-x-executable"); implicitSize: 18; mipmap: true }
                                                                Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 46; text: modelData.name || modelData.id; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; elide: Text.ElideRight }
                                                                Text { anchors.verticalCenter: parent.verticalCenter; text: "+"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true }
                                                            }
                                                            MouseArea {
                                                                anchors.fill: parent
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    const arr = Array.isArray(Theme.dockPinnedApps) ? Theme.dockPinnedApps.slice() : [];
                                                                    const aid = String(modelData.id || modelData.name || "app").replace(/\.desktop$/i, "");
                                                                    const execStr = String(modelData.execString || "").replace(/%[fFuUdDnNickvm]/g, "").trim();
                                                                    const cmdArr = execStr ? execStr.split(/\s+/) : ["gtk-launch", aid];
                                                                    arr.push({
                                                                        id: aid,
                                                                        name: String(modelData.name || aid),
                                                                        icon: String(modelData.icon || aid),
                                                                        cmd: cmdArr,
                                                                        match: aid.toLowerCase()
                                                                    });
                                                                    Theme.dockPinnedApps = arr;
                                                                    Theme.settingsChanged();
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Tabla moderna minimalista de programas fijados
                                    Rectangle {
                                        width: parent.width
                                        height: dockTblCol.implicitHeight
                                        radius: 12
                                        color: Theme.cardBg
                                        border.width: 1
                                        border.color: Theme.borderSubtle
                                        clip: true

                                        Column {
                                            id: dockTblCol
                                            width: parent.width

                                            // Cabecera de tabla
                                            Rectangle {
                                                width: parent.width
                                                height: 28
                                                color: Qt.rgba(1, 1, 1, 0.04)
                                                Row {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 12
                                                    anchors.rightMargin: 12
                                                    Text { width: parent.width * 0.55; anchors.verticalCenter: parent.verticalCenter; text: "PROGRAMA"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }
                                                    Text { width: parent.width * 0.30; anchors.verticalCenter: parent.verticalCenter; text: "IDENTIFICADOR"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }
                                                    Text { width: parent.width * 0.15; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: "QUITAR"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }
                                                }
                                            }

                                            Repeater {
                                                model: Array.isArray(Theme.dockPinnedApps) ? Theme.dockPinnedApps : []
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    required property int index
                                                    readonly property var resolved: (typeof modelData === "string") ? (settingsWin.dockBuiltinCatalog[modelData] || { id: modelData, name: modelData, icon: modelData, match: modelData }) : modelData
                                                    width: dockTblCol.width
                                                    height: 38
                                                    color: rowH.hovered ? Qt.rgba(1, 1, 1, 0.03) : "transparent"
                                                    HoverHandler { id: rowH }

                                                    Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.borderSubtle; opacity: 0.5 }

                                                    Row {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 12
                                                        anchors.rightMargin: 12
                                                        Row {
                                                            width: parent.width * 0.55
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            spacing: 8
                                                            IconImage { anchors.verticalCenter: parent.verticalCenter; source: Quickshell.iconPath(resolved.icon || "", "application-x-executable"); implicitSize: 18; mipmap: true }
                                                            Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 28; text: resolved.name || resolved.id; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true; elide: Text.ElideRight }
                                                        }
                                                        Text {
                                                            width: parent.width * 0.30
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            text: resolved.id || resolved.match || "app"
                                                            color: Theme.textMuted
                                                            font.family: Theme.fontMono
                                                            font.pixelSize: 10
                                                            elide: Text.ElideRight
                                                        }
                                                        Item {
                                                            width: parent.width * 0.15
                                                            height: parent.height
                                                            Rectangle {
                                                                anchors.right: parent.right
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: 22; height: 22; radius: 6
                                                                color: rmRowH.hovered ? Qt.rgba(244/255, 63/255, 94/255, 0.25) : "transparent"
                                                                Text { anchors.centerIn: parent; text: "✕"; color: rmRowH.hovered ? "#fb7185" : Theme.textMuted; font.pixelSize: 10; font.bold: true }
                                                                HoverHandler { id: rmRowH }
                                                                MouseArea {
                                                                    anchors.fill: parent
                                                                    cursorShape: Qt.PointingHandCursor
                                                                    onClicked: {
                                                                        const arr = Array.isArray(Theme.dockPinnedApps) ? Theme.dockPinnedApps.slice() : [];
                                                                        arr.splice(index, 1);
                                                                        Theme.dockPinnedApps = arr;
                                                                        Theme.settingsChanged();
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    text: "Estilo del Dock"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }

                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { id: "drop", label: "Gota / Cóncava",  sub: "Curvo cóncavo abajo" },
                                            { id: "pill", label: "Píldora Flotante", sub: "Separado del borde" },
                                            { id: "bar",  label: "Rectangular",     sub: "Base recta inferior" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.dockStyle === modelData.id
                                            width: (parent.width - 20) / 3
                                            height: 60
                                            radius: 14
                                            color: act ? Theme.accentSoft : Theme.cardBg
                                            border.width: act ? 2 : 1
                                            border.color: act ? Theme.accent : Theme.borderSubtle
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: 2
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.label
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.sub
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 9
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.dockStyle = modelData.id;
                                                    Theme.dockConcave = (modelData.id === "drop");
                                                    if (modelData.id === "drop") Theme.dockMargin = 0;
                                                    else if (modelData.id === "pill" && Theme.dockMargin === 0) Theme.dockMargin = 10;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Dock -> Comportamiento
                            Column {
                                visible: settingsWin.dockSubTab === "behavior"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Ocultar automáticamente"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { id: "visible",     label: "Apagado (Visible)" },
                                            { id: "hidden",      label: "Encendido (Oculto)" },
                                            { id: "intellihide", label: "Inteligente" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.dockMode === modelData.id
                                            width: (parent.width - 20) / 3
                                            height: 36
                                            radius: 12
                                            color: act ? Theme.accent : Theme.cardBg
                                            border.width: 1
                                            border.color: act ? "transparent" : Theme.borderSubtle
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: act ? "#090d16" : Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.dockMode = modelData.id;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰇘"
                                    titleText: "Mostrar puntos indicadores"
                                    subtitleText: "Muestra puntos de color debajo de las aplicaciones fijadas/activas"
                                    checked: Theme.dockShowDots
                                    onToggled: function(nv) {
                                        Theme.dockShowDots = nv;
                                        Theme.settingsChanged();
                                    }
                                }
                            }

                            // Dock -> Disposición
                            Column {
                                visible: settingsWin.dockSubTab === "layout"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Tamaño del icono (" + Theme.dockIconSize + "px)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰀻"
                                    minValue: 26
                                    maxValue: 54
                                    value: Theme.dockIconSize
                                    onMoved: function(nv) {
                                        Theme.dockIconSize = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Espaciado de elementos (" + Theme.dockSpacing + "px)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰘖"
                                    minValue: 2
                                    maxValue: 20
                                    value: Theme.dockSpacing
                                    onMoved: function(nv) {
                                        Theme.dockSpacing = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Escala del Dock (" + Math.round(Theme.dockScale * 100) + "%)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰁌"
                                    minValue: 75
                                    maxValue: 130
                                    value: Math.round(Theme.dockScale * 100)
                                    onMoved: function(nv) {
                                        Theme.dockScale = nv / 100.0;
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Margen del borde (" + Theme.dockMargin + "px)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰹳"
                                    minValue: 0
                                    maxValue: 26
                                    value: Theme.dockMargin
                                    onMoved: function(nv) {
                                        Theme.dockMargin = nv;
                                        Theme.settingsChanged();
                                    }
                                }
                            }

                            // Dock -> Forma
                            Column {
                                visible: settingsWin.dockSubTab === "shape"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Radio de esquina (" + Theme.dockRadius + "px)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰘞"
                                    minValue: 0
                                    maxValue: 32
                                    value: Theme.dockRadius
                                    onMoved: function(nv) {
                                        Theme.dockRadius = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰕮"
                                    titleText: "Esquinas de borde cóncavo"
                                    subtitleText: "Recorta hacia dentro las esquinas pegadas al borde inferior (requiere margen 0)"
                                    checked: Theme.dockConcave
                                    onToggled: function(nv) {
                                        Theme.dockConcave = nv;
                                        if (nv) {
                                            Theme.dockStyle = "drop";
                                            Theme.dockMargin = 0;
                                        } else {
                                            Theme.dockStyle = "pill";
                                        }
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Ancho del borde (" + Theme.dockBorderWidth.toFixed(1) + "px)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰗘"
                                    minValue: 0
                                    maxValue: 40
                                    value: Math.round(Theme.dockBorderWidth * 10)
                                    onMoved: function(nv) {
                                        Theme.dockBorderWidth = nv / 10.0;
                                        Theme.settingsChanged();
                                    }
                                }
                            }

                            // Dock -> Efectos
                            Column {
                                visible: settingsWin.dockSubTab === "effects"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Opacidad del fondo del Dock (" + Math.round(Theme.dockOpacity * 100) + "%)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰃟"
                                    minValue: 0
                                    maxValue: 100
                                    value: Math.round(Theme.dockOpacity * 100)
                                    onMoved: function(nv) {
                                        Theme.dockOpacity = nv / 100.0;
                                        Theme.settingsChanged();
                                    }
                                }
                            }

                            // Dock -> Estilo de enfoque
                            Column {
                                visible: settingsWin.dockSubTab === "focus"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Efecto al pasar el puntero"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { id: "magnify", label: "Solo ampliación (Noctalia)" },
                                            { id: "border",  label: "Con borde resaltado" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.dockHoverStyle === modelData.id
                                            width: (parent.width - 10) / 2
                                            height: 36
                                            radius: 12
                                            color: act ? Theme.accent : Theme.cardBg
                                            border.width: 1
                                            border.color: act ? "transparent" : Theme.borderSubtle
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: act ? "#090d16" : Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.dockHoverStyle = modelData.id;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰍉"
                                    titleText: "Ampliación (Estilo macOS)"
                                    subtitleText: "Amplía los iconos del dock al pasar el puntero"
                                    checked: Theme.dockMagnify
                                    onToggled: function(nv) {
                                        Theme.dockMagnify = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    visible: Theme.dockMagnify
                                    text: "Escala de ampliación (" + Theme.dockMagnifyScale.toFixed(2) + "x)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    visible: Theme.dockMagnify
                                    width: parent.width
                                    iconGlyph: "󰁌"
                                    minValue: 100
                                    maxValue: 170
                                    value: Math.round(Theme.dockMagnifyScale * 100)
                                    onMoved: function(nv) {
                                        Theme.dockMagnifyScale = nv / 100.0;
                                        Theme.settingsChanged();
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 6. BARRA Y PANELES
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "bar"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰕮  Barra y Paneles"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Text {
                                text: "Tipo de Barra"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }

                            Grid {
                                width: parent.width
                                columns: 3
                                columnSpacing: 10
                                rowSpacing: 10
                                Repeater {
                                    model: [
                                        { id: "pills",        label: "Islas (Pills)",  sub: "Módulos separados" },
                                        { id: "drop",         label: "Gota / Notch",   sub: "Esquinas curvas" },
                                        { id: "floating",     label: "Flotante",       sub: "Barra continua" },
                                        { id: "rectangular",  label: "Rectangular",    sub: "Borde completo" },
                                        { id: "compact",      label: "Compacta",       sub: "Cápsula ajustada" },
                                        { id: "minimal",      label: "Minimalista",    sub: "Sin fondo de barra" },
                                        { id: "trapezoid",    label: "Biselada",       sub: "Trapecio angular" },
                                        { id: "split",        label: "Rombo / Alas",   sub: "Dividida con rombo" },
                                        { id: "notch_center", label: "Muesca Central", sub: "Centro destacado" },
                                        { id: "ribbon",       label: "Cinta / Chevron",sub: "Puntas en V" },
                                        { id: "arc",          label: "Arco Orgánico",  sub: "Curva suave central" },
                                        { id: "hud",          label: "HUD / Cyber",    sub: "Esquinas octogonales" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: Theme.barStyle === modelData.id
                                        width: (parent.width - 20) / 3
                                        height: 76
                                        radius: 14
                                        color: act ? Theme.accentSoft : Theme.cardBg
                                        border.width: act ? 2 : 1
                                        border.color: act ? Theme.accent : Theme.borderSubtle
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 6
                                            width: parent.width - 16
                                            Item {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 72
                                                height: 16
                                                Rectangle {
                                                    visible: modelData.id !== "trapezoid" && modelData.id !== "split" && modelData.id !== "notch_center" && modelData.id !== "ribbon" && modelData.id !== "arc" && modelData.id !== "hud"
                                                    anchors.centerIn: parent
                                                    width: modelData.id === "compact" ? 50 : 68
                                                    height: 14
                                                    radius: modelData.id === "rectangular" ? 0 : (modelData.id === "drop" ? 0 : 7)
                                                    bottomLeftRadius: modelData.id === "drop" ? 8 : (modelData.id === "rectangular" ? 0 : 7)
                                                    bottomRightRadius: modelData.id === "drop" ? 8 : (modelData.id === "rectangular" ? 0 : 7)
                                                    color: (modelData.id === "pills" || modelData.id === "minimal") ? "transparent" : Theme.accent
                                                    border.width: modelData.id === "minimal" ? 1 : 0
                                                    border.color: Theme.accent
                                                    Row {
                                                        visible: modelData.id === "pills"
                                                        anchors.centerIn: parent
                                                        spacing: 4
                                                        Rectangle { width: 18; height: 10; radius: 5; color: Theme.accent }
                                                        Rectangle { width: 22; height: 10; radius: 5; color: Theme.accent }
                                                        Rectangle { width: 18; height: 10; radius: 5; color: Theme.accent }
                                                    }
                                                }
                                                Canvas {
                                                    visible: modelData.id === "trapezoid" || modelData.id === "split" || modelData.id === "notch_center" || modelData.id === "ribbon" || modelData.id === "arc" || modelData.id === "hud"
                                                    anchors.fill: parent
                                                    onVisibleChanged: if (visible) requestPaint()
                                                    Connections {
                                                        target: Theme
                                                        function onAccentChanged() { requestPaint(); }
                                                    }
                                                    onPaint: {
                                                        const ctx = getContext("2d");
                                                        ctx.clearRect(0, 0, width, height);
                                                        ctx.fillStyle = Theme.accent;
                                                        if (modelData.id === "trapezoid") {
                                                            ctx.beginPath();
                                                            ctx.moveTo(2, 2); ctx.lineTo(70, 2); ctx.lineTo(62, 14); ctx.lineTo(10, 14);
                                                            ctx.closePath(); ctx.fill();
                                                        } else if (modelData.id === "split") {
                                                            ctx.beginPath();
                                                            ctx.moveTo(2, 3); ctx.lineTo(22, 3); ctx.lineTo(26, 13); ctx.lineTo(6, 13);
                                                            ctx.closePath(); ctx.fill();
                                                            ctx.beginPath();
                                                            ctx.moveTo(29, 8); ctx.lineTo(36, 2); ctx.lineTo(43, 8); ctx.lineTo(36, 14);
                                                            ctx.closePath(); ctx.fill();
                                                            ctx.beginPath();
                                                            ctx.moveTo(50, 3); ctx.lineTo(70, 3); ctx.lineTo(66, 13); ctx.lineTo(46, 13);
                                                            ctx.closePath(); ctx.fill();
                                                        } else if (modelData.id === "notch_center") {
                                                            ctx.beginPath();
                                                            ctx.moveTo(2, 2); ctx.lineTo(70, 2); ctx.lineTo(70, 9);
                                                            ctx.lineTo(48, 9); ctx.lineTo(44, 15); ctx.lineTo(28, 15); ctx.lineTo(24, 9); ctx.lineTo(2, 9);
                                                            ctx.closePath(); ctx.fill();
                                                        } else if (modelData.id === "ribbon") {
                                                            ctx.beginPath();
                                                            ctx.moveTo(2, 2); ctx.lineTo(70, 2); ctx.lineTo(62, 8); ctx.lineTo(70, 14); ctx.lineTo(2, 14); ctx.lineTo(10, 8);
                                                            ctx.closePath(); ctx.fill();
                                                        } else if (modelData.id === "arc") {
                                                            ctx.beginPath();
                                                            ctx.moveTo(2, 2); ctx.lineTo(70, 2); ctx.lineTo(70, 9);
                                                            ctx.quadraticCurveTo(50, 9, 44, 15); ctx.lineTo(28, 15);
                                                            ctx.quadraticCurveTo(22, 9, 2, 9);
                                                            ctx.closePath(); ctx.fill();
                                                        } else if (modelData.id === "hud") {
                                                            ctx.beginPath();
                                                            ctx.moveTo(7, 2); ctx.lineTo(65, 2); ctx.lineTo(70, 7); ctx.lineTo(70, 9);
                                                            ctx.lineTo(65, 14); ctx.lineTo(7, 14); ctx.lineTo(2, 9); ctx.lineTo(2, 7);
                                                            ctx.closePath(); ctx.fill();
                                                        }
                                                    }
                                                }
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: modelData.label
                                                color: Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: modelData.sub
                                                color: Theme.textMuted
                                                font.family: Theme.fontSans
                                                font.pixelSize: 9
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.barStyle = modelData.id;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            SettingToggleCard {
                                iconGlyph: "󰝘"
                                titleText: "Burbujas en los módulos"
                                subtitleText: Theme.barItemBubbles ? "Cada bloque tiene su propia burbuja" : "Directo en la barra (sin burbujas internas)"
                                checked: Theme.barItemBubbles
                                onToggled: function(nv) {
                                    Theme.barItemBubbles = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Text {
                                text: "Diseño de Escritorios (Números / Indicadores)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }

                            Row {
                                width: parent.width
                                spacing: 8
                                Repeater {
                                    model: [
                                        { id: "pills",   label: "Píldoras",  sample: "1 2 3" },
                                        { id: "circles", label: "Círculos",  sample: "① ② ③" },
                                        { id: "dots",    label: "Puntos",    sample: "• ● •" },
                                        { id: "roman",   label: "Romanos",   sample: "I II III" },
                                        { id: "blocks",  label: "Bloques",   sample: "E1 E2" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: Theme.barWorkspaceStyle === modelData.id
                                        width: (parent.width - 32) / 5
                                        height: 54
                                        radius: 12
                                        color: act ? Theme.accentSoft : Theme.cardBg
                                        border.width: act ? 2 : 1
                                        border.color: act ? Theme.accent : Theme.borderSubtle
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 3
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.sample; color: act ? Theme.accentLight : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true }
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: act }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.barWorkspaceStyle = modelData.id;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                Repeater {
                                    model: [
                                        { id: "top",    label: "󰁝  Arriba (Superior)" },
                                        { id: "bottom", label: "󰁅  Abajo (Inferior)" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: Theme.barPosition === modelData.id
                                        width: (parent.width - 10) / 2
                                        height: 36
                                        radius: 12
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.barPosition = modelData.id;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "Largo / Ancho de la Barra (" + Theme.barWidthPct + "%)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                width: parent.width
                                iconGlyph: "󰘕"
                                minValue: 50
                                maxValue: 100
                                value: Theme.barWidthPct
                                onMoved: function(nv) {
                                    Theme.barWidthPct = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Text {
                                text: "Altura de la Barra (" + Theme.barHeight + "px)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                width: parent.width
                                iconGlyph: "󰘖"
                                minValue: 34
                                maxValue: 58
                                value: Theme.barHeight
                                onMoved: function(nv) {
                                    Theme.barHeight = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Text {
                                text: "Distancia a los Bordes (" + Theme.barMargin + "px)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                width: parent.width
                                iconGlyph: "󰹳"
                                minValue: 0
                                maxValue: 28
                                value: Theme.barMargin
                                onMoved: function(nv) {
                                    Theme.barMargin = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Text {
                                text: "Tamaño de Iconos y Texto (" + Math.round(Theme.barIconScale * 100) + "%)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                width: parent.width
                                iconGlyph: "󰀻"
                                minValue: 80
                                maxValue: 125
                                value: Math.round(Theme.barIconScale * 100)
                                onMoved: function(nv) {
                                    Theme.barIconScale = nv / 100.0;
                                    Theme.settingsChanged();
                                }
                            }

                            SettingToggleCard {
                                iconGlyph: "󰈉"
                                titleText: "Auto-ocultar Barra (Autohide)"
                                subtitleText: Theme.barAutohide ? "Se oculta hasta acercar el puntero al borde" : "Siempre visible"
                                checked: Theme.barAutohide
                                onToggled: function(nv) {
                                    Theme.barAutohide = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Text {
                                text: "Botones visibles en la Barra (Colocar / Quitar)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }

                            Rectangle {
                                width: parent.width
                                height: barBtnGrid.implicitHeight + 16
                                radius: 14
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle

                                Grid {
                                    id: barBtnGrid
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    columns: 2
                                    columnSpacing: 10
                                    rowSpacing: 6
                                    Repeater {
                                        model: [
                                            { prop: "barShowBrand",       label: "Logo / Lanzador" },
                                            { prop: "barShowWorkspaces",  label: "Escritorios" },
                                            { prop: "barShowWindowTitle", label: "Ventana activa" },
                                            { prop: "barShowOverview",    label: "Vista de Tareas" },
                                            { prop: "barShowSnap",        label: "Snap Layouts" },
                                            { prop: "barShowClock",       label: "Reloj / Hub" },
                                            { prop: "barShowMedia",       label: "Reproductor Media" },
                                            { prop: "barShowWinCount",    label: "Contador ventanas" },
                                            { prop: "barShowUpdates",     label: "Actualizaciones" },
                                            { prop: "barShowWayland",     label: "Botón Wayland" },
                                            { prop: "barShowSystem",      label: "CPU / RAM" },
                                            { prop: "barShowTray",        label: "Bandeja (Red/Vol/Bat)" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool on: Boolean(Theme[modelData.prop])
                                            width: (barBtnGrid.width - 10) / 2
                                            height: 34
                                            radius: 10
                                            color: bRowH.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                                            HoverHandler { id: bRowH }
                                            Row {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: parent.width - 36
                                                    text: modelData.label
                                                    color: on ? Theme.textPrimary : Theme.textMuted
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                    font.bold: on
                                                    elide: Text.ElideRight
                                                }
                                                Rectangle {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 34; height: 18; radius: 9
                                                    color: on ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                                    Behavior on color { ColorAnimation { duration: 150 } }
                                                    Rectangle {
                                                        width: 12; height: 12; radius: 6
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        x: on ? parent.width - width - 3 : 3
                                                        color: on ? "#090d16" : Theme.textSecondary
                                                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                                    }
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme[modelData.prop] = !Theme[modelData.prop];
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 7. LANZADOR
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "launcher"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰀻  Lanzador de Aplicaciones"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Text {
                                text: "Estilo del Menú de Aplicaciones"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            Row {
                                width: parent.width
                                spacing: 10
                                Repeater {
                                    model: [
                                        { id: "modern",      label: "Moderno (Actual)" },
                                        { id: "traditional", label: "Tradicional" },
                                        { id: "panel",       label: "Panel con Wallpaper" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: Theme.launcherStyle === modelData.id
                                        width: (parent.width - 20) / 3
                                        height: 36
                                        radius: 12
                                        color: act ? Theme.accent : (lStHov.hovered ? Qt.rgba(1, 1, 1, 0.1) : Theme.cardBg)
                                        border.width: 1
                                        border.color: act ? Theme.accent : Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        HoverHandler { id: lStHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.launcherStyle = modelData.id;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "Columnas de la Cuadrícula (" + Theme.launcherCols + " columnas)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            Row {
                                width: parent.width
                                spacing: 10
                                Repeater {
                                    model: [4, 5, 6]
                                    delegate: Rectangle {
                                        required property int modelData
                                        readonly property bool act: Theme.launcherCols === modelData
                                        width: (parent.width - 20) / 3
                                        height: 36
                                        radius: 12
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData + " Columnas"
                                            color: act ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.launcherCols = modelData;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: openLchLbl.implicitWidth + 28
                                height: 38
                                radius: 14
                                color: Theme.accent
                                Text {
                                    id: openLchLbl
                                    anchors.centerIn: parent
                                    text: "󰀻  Abrir Lanzador Ahora"
                                    color: "#090d16"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.settingsOpen = false;
                                        Theme.launcherOpen = true;
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 8. NOTIFICACIONES Y OSD
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "notifications"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰂚  Notificaciones y OSD"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            SettingToggleCard {
                                iconGlyph: "󰂛"
                                titleText: "Modo No Molestar (DND)"
                                subtitleText: Theme.dndActive ? "Avisos emergentes silenciados" : "Mostrando notificaciones en tiempo real"
                                checked: Theme.dndActive
                                onToggled: function(nv) {
                                    Theme.dndActive = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Text {
                                text: "Duración de Notificaciones (" + (Theme.notifDurationMs / 1000).toFixed(1) + "s)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                width: parent.width
                                iconGlyph: "󰔚"
                                minValue: 2000
                                maxValue: 10000
                                value: Theme.notifDurationMs
                                onMoved: function(nv) {
                                    Theme.notifDurationMs = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            SettingToggleCard {
                                iconGlyph: "󰕾"
                                titleText: "Mostrar OSD de Volumen y Brillo"
                                subtitleText: "Indicador flotante al cambiar volumen o brillo"
                                checked: Theme.osdEnabled
                                onToggled: function(nv) {
                                    Theme.osdEnabled = nv;
                                    Theme.settingsChanged();
                                }
                            }

                            Row {
                                spacing: 10
                                Rectangle {
                                    width: tstNotifLbl.implicitWidth + 26
                                    height: 36
                                    radius: 14
                                    color: Theme.accent
                                    Text {
                                        id: tstNotifLbl
                                        anchors.centerIn: parent
                                        text: "󰂚  Probar Notificación"
                                        color: "#090d16"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Theme.notify("Aphelio Shell", "Notificación de prueba", "El sistema de avisos funciona correctamente.")
                                    }
                                }
                                Rectangle {
                                    width: tstOsdLbl.implicitWidth + 26
                                    height: 36
                                    radius: 14
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Text {
                                        id: tstOsdLbl
                                        anchors.centerIn: parent
                                        text: "󰕾  Probar OSD"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Theme.showOsd("󰕾", "Volumen", Theme.volumePct)
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 9. CAPTURA DE PANTALLA (ESTILO NOCTALIA)
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "screenshot"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰹑  Captura de Pantalla"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Row {
                                spacing: 6
                                Repeater {
                                    model: [
                                        { id: "capture", label: "Captura" },
                                        { id: "output",  label: "Salida y Formato" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: settingsWin.shotSubTab === modelData.id
                                        height: 30
                                        width: shtLbl.implicitWidth + 20
                                        radius: 10
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            id: shtLbl
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWin.shotSubTab = modelData.id
                                        }
                                    }
                                }
                            }

                            Column {
                                visible: settingsWin.shotSubTab === "capture"
                                width: parent.width
                                spacing: 12

                                SettingToggleCard {
                                    iconGlyph: "󰍹"
                                    titleText: "Congelar Pantalla al Seleccionar Región"
                                    subtitleText: "Mantiene fijo el contenido en movimiento mientras seleccionas el área"
                                    checked: Theme.shotFreezeScreen
                                    onToggled: function(nv) {
                                        Theme.shotFreezeScreen = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰇀"
                                    titleText: "Mostrar Cursor en la Captura"
                                    subtitleText: "Incluye el puntero del ratón en las capturas (grim -c)"
                                    checked: Theme.shotShowCursor
                                    onToggled: function(nv) {
                                        Theme.shotShowCursor = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Row {
                                    spacing: 10
                                    Rectangle {
                                        width: fullShotLbl.implicitWidth + 26
                                        height: 38
                                        radius: 14
                                        color: Theme.accent
                                        Text {
                                            id: fullShotLbl
                                            anchors.centerIn: parent
                                            text: "󰹑  Capturar Pantalla Completa"
                                            color: "#090d16"
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.settingsOpen = false;
                                                const curFlag = Theme.shotShowCursor ? "-c " : "";
                                                const ext = Theme.shotFormat;
                                                const clipCmd = Theme.shotCopyClipboard ? "&& wl-copy < \"$F\" " : "";
                                                Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/Imágenes/Capturas\"; F=\"$HOME/Imágenes/Capturas/Captura_$(date +%Y%m%d_%H%M%S)." + ext + "\"; sleep 0.3 && grim " + curFlag + "-t " + ext + " \"$F\" " + clipCmd + "&& notify-send 'Captura guardada' \"$F\""]);
                                            }
                                        }
                                    }
                                    Rectangle {
                                        width: areaShotLbl.implicitWidth + 26
                                        height: 38
                                        radius: 14
                                        color: Theme.cardBg
                                        border.width: 1
                                        border.color: Theme.borderSubtle
                                        Text {
                                            id: areaShotLbl
                                            anchors.centerIn: parent
                                            text: "󰩭  Capturar Región"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.settingsOpen = false;
                                                const curFlag = Theme.shotShowCursor ? "-c " : "";
                                                const ext = Theme.shotFormat;
                                                const clipCmd = Theme.shotCopyClipboard ? "&& wl-copy < \"$F\" " : "";
                                                Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/Imágenes/Capturas\"; F=\"$HOME/Imágenes/Capturas/Region_$(date +%Y%m%d_%H%M%S)." + ext + "\"; sleep 0.3 && grim " + curFlag + "-t " + ext + " -g \"$(slurp)\" \"$F\" " + clipCmd + "&& notify-send 'Captura guardada' \"$F\""]);
                                            }
                                        }
                                    }
                                }
                            }

                            Column {
                                visible: settingsWin.shotSubTab === "output"
                                width: parent.width
                                spacing: 12

                                SettingToggleCard {
                                    iconGlyph: "󰆏"
                                    titleText: "Copiar al Portapapeles"
                                    subtitleText: "Copia automáticamente la imagen con wl-copy"
                                    checked: Theme.shotCopyClipboard
                                    onToggled: function(nv) {
                                        Theme.shotCopyClipboard = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰆓"
                                    titleText: "Guardar en Archivo"
                                    subtitleText: "Directorio: " + Theme.shotDir
                                    checked: Theme.shotSaveFile
                                    onToggled: function(nv) {
                                        Theme.shotSaveFile = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Text {
                                    text: "Formato de Archivo"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: ["png", "jpeg"]
                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool act: Theme.shotFormat === modelData
                                            width: (parent.width - 10) / 2
                                            height: 36
                                            radius: 12
                                            color: act ? Theme.accent : Theme.cardBg
                                            border.width: 1
                                            border.color: act ? "transparent" : Theme.borderSubtle
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.toUpperCase()
                                                color: act ? "#090d16" : Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.shotFormat = modelData;
                                                    Theme.settingsChanged();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 10. PANTALLA Y COLOR
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "display"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰃠  Pantalla, Brillo, Color y Resolución"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Text {
                                text: "Brillo de Pantalla (" + Theme.brightnessPct + "%)"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                width: parent.width
                                iconGlyph: "󰃠"
                                minValue: 10
                                maxValue: 100
                                value: Theme.brightnessPct
                                onMoved: function(nv) {
                                    Theme.brightnessPct = nv;
                                    Quickshell.execDetached(["bash", "-c", "brightnessctl set " + nv + "% 2>/dev/null || true"]);
                                }
                            }

                            Text {
                                text: "Temperatura de Color (Frío ↔ Cálido): " + Theme.screenTempK + "K"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                width: parent.width
                                iconGlyph: "󰖔"
                                minValue: 2800
                                maxValue: 7500
                                value: Theme.screenTempK
                                onMoved: function(nv) { settingsWin.applyScreenTemp(nv); }
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                Repeater {
                                    model: [
                                        { k: 3400, label: "Cálido (3400K)" },
                                        { k: 5000, label: "Suave (5000K)" },
                                        { k: 6500, label: "Neutro (6500K)" },
                                        { k: 7300, label: "Frío (7300K)" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: Math.abs(Theme.screenTempK - modelData.k) < 150
                                        width: (parent.width - 30) / 4
                                        height: 34
                                        radius: 12
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWin.applyScreenTemp(modelData.k)
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "Resolución (" + settingsWin.outputName + " • Actual: " + settingsWin.outputRes + ")"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            Flow {
                                width: parent.width
                                spacing: 8
                                Repeater {
                                    model: settingsWin.availableModes
                                    delegate: Rectangle {
                                        required property string modelData
                                        readonly property bool act: settingsWin.outputRes === modelData
                                        width: 126
                                        height: 34
                                        radius: 12
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: act ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                settingsWin.outputRes = modelData;
                                                Quickshell.execDetached(["wlr-randr", "--output", settingsWin.outputName, "--mode", modelData]);
                                                Theme.notify("Pantalla", "Resolución aplicada", settingsWin.outputName + " -> " + modelData);
                                            }
                                        }
                                    }
                                }
                            }

                            SettingToggleCard {
                                iconGlyph: "󰅶"
                                titleText: "Modo Despierto (Evitar Suspensión)"
                                subtitleText: Theme.awakeActive ? "El equipo no se suspenderá automáticamente" : "Gestión de energía normal activa"
                                checked: Theme.awakeActive
                                onToggled: function(nv) {
                                    Theme.awakeActive = nv;
                                    Theme.notify("Energía", nv ? "Modo Despierto activo" : "Modo Despierto desactivado", "Estado actualizado.");
                                }
                            }

                            SettingToggleCard {
                                iconGlyph: "󰍽"
                                titleText: "Desplazamiento Natural del Ratón (Invertir Rueda)"
                                subtitleText: Theme.naturalScroll ? "Scroll invertido (estilo touchpad)" : "Scroll clásico estándar (arriba = subir)"
                                checked: Theme.naturalScroll
                                onToggled: function(nv) {
                                    settingsWin.applyNaturalScroll(nv);
                                    Theme.notify("Ratón", nv ? "Scroll natural activado" : "Scroll estándar restaurado", "Aplicado en compositor Labwc.");
                                }
                            }
                        }

                        // ==========================================
                        // 11. RED, VPN Y BLUETOOTH (100% INTEGRADO AQUÍ MISMO)
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "network"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰖩  Red, Wi-Fi, VPN y Bluetooth (Integrado)"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            SettingToggleCard {
                                iconGlyph: "󰀝"
                                titleText: "Modo Avión"
                                subtitleText: "Red activa: " + Theme.wifiSsid + " (" + Theme.netDeviceType + ")"
                                checked: Theme.airplaneActive
                                onToggled: function(nv) {
                                    Theme.airplaneActive = nv;
                                    Quickshell.execDetached(["nmcli", "radio", "all", nv ? "off" : "on"]);
                                    Theme.notify("Red", nv ? "Modo Avión activado" : "Radios activadas", "Estado de red actualizado.");
                                }
                            }

                            SettingToggleCard {
                                iconGlyph: "󰦝"
                                titleText: "Firewall UFW (Aphelio Shield)"
                                subtitleText: Theme.ufwActive ? "Protección de red activa" : "Firewall desactivado"
                                checked: Theme.ufwActive
                                onToggled: function(nextState) {
                                    Theme.ufwActive = nextState;
                                    ufwToggleProc.command = nextState
                                        ? ["sudo", "-n", "ufw", "--force", "enable"]
                                        : ["sudo", "-n", "ufw", "disable"];
                                    ufwToggleProc.running = true;
                                }
                            }

                            // --- WI-FI INTEGRADO ---
                            Item {
                                width: parent.width
                                height: 28
                                Text {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Redes Wi-Fi Disponibles"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: wifiBtnLbl.implicitWidth + 20
                                    height: 26
                                    radius: 13
                                    color: Theme.accent
                                    Text {
                                        id: wifiBtnLbl
                                        anchors.centerIn: parent
                                        text: settingsWin.wifiScanning ? "Escaneando..." : "󰑓  Escanear Wi-Fi"
                                        color: "#090d16"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            settingsWin.wifiScanning = true;
                                            wifiScanProc.running = true;
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: settingsWin.wifiList.length === 0
                                width: parent.width
                                height: 44
                                radius: 12
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle
                                Text {
                                    anchors.centerIn: parent
                                    text: "Pulsa 'Escanear Wi-Fi' para listar redes cercanas (Ethernet activo: " + Theme.wifiSsid + ")"
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                }
                            }

                            Repeater {
                                model: settingsWin.wifiList
                                delegate: Column {
                                    required property var modelData
                                    width: parent.width
                                    spacing: 6

                                    Rectangle {
                                        width: parent.width
                                        height: 46
                                        radius: 12
                                        color: Theme.cardBg
                                        border.width: 1
                                        border.color: modelData.active ? Theme.accent : Theme.borderSubtle

                                        Item {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            Text {
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: (modelData.active ? "󰤨  " : "󰤢  ") + modelData.ssid + "  (" + modelData.signal + "% • " + modelData.sec + ")"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: modelData.active
                                            }
                                            Rectangle {
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 88
                                                height: 26
                                                radius: 11
                                                color: modelData.active ? "#34d399" : Theme.accent
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.active ? "Desconectar" : "Conectar"
                                                    color: "#090d16"
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (modelData.active) {
                                                            Quickshell.execDetached(["nmcli", "con", "down", modelData.ssid]);
                                                            wifiScanProc.running = true;
                                                        } else if (modelData.sec === "Abierta" || modelData.sec === "--") {
                                                            Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid]);
                                                            wifiScanProc.running = true;
                                                        } else {
                                                            settingsWin.selectedWifiSsid = (settingsWin.selectedWifiSsid === modelData.ssid) ? "" : modelData.ssid;
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Contraseña Wi-Fi inline
                                    Row {
                                        visible: settingsWin.selectedWifiSsid === modelData.ssid && !modelData.active
                                        width: parent.width
                                        spacing: 8

                                        Rectangle {
                                            width: parent.width - 104
                                            height: 34
                                            radius: 10
                                            color: Qt.rgba(0, 0, 0, 0.35)
                                            border.width: 1
                                            border.color: Theme.accent
                                            TextInput {
                                                id: wifiPwdInput
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                verticalAlignment: Text.AlignVCenter
                                                echoMode: TextInput.Password
                                                color: Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "Contraseña para " + modelData.ssid + "..."
                                                    color: Theme.textMuted
                                                    font.pixelSize: 11
                                                    visible: wifiPwdInput.text.length === 0
                                                }
                                            }
                                        }
                                        Rectangle {
                                            width: 96
                                            height: 34
                                            radius: 10
                                            color: Theme.accent
                                            Text {
                                                anchors.centerIn: parent
                                                text: "Unirse"
                                                color: "#090d16"
                                                font.family: Theme.fontSans
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid, "password", wifiPwdInput.text]);
                                                    settingsWin.selectedWifiSsid = "";
                                                    wifiScanProc.running = true;
                                                    Theme.notify("Wi-Fi", "Conectando a " + modelData.ssid, "Verificando credenciales...");
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // --- VPN INTEGRADO (SIN VENTANAS EXTERNAS) ---
                            Text {
                                text: "Túneles VPN (OpenVPN / WireGuard) — Gestión Directa"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Row {
                                width: parent.width
                                spacing: 8

                                Rectangle {
                                    width: parent.width - 138
                                    height: 36
                                    radius: 12
                                    color: Qt.rgba(1, 1, 1, 0.06)
                                    border.width: 1
                                    border.color: vpnPathInput.activeFocus ? Theme.accent : Theme.borderSubtle
                                    TextInput {
                                        id: vpnPathInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        verticalAlignment: Text.AlignVCenter
                                        color: Theme.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        clip: true
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Ruta de archivo .ovpn o WireGuard .conf..."
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            visible: vpnPathInput.text.length === 0
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 130
                                    height: 36
                                    radius: 12
                                    color: Theme.accent
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒃  Importar VPN"
                                        color: "#090d16"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const p = vpnPathInput.text.trim();
                                            if (p.length === 0) return;
                                            const t = p.toLowerCase().endsWith(".conf") ? "wireguard" : "openvpn";
                                            Quickshell.execDetached(["nmcli", "connection", "import", "type", t, "file", p]);
                                            vpnPathInput.text = "";
                                            vpnProc.running = true;
                                            Theme.notify("VPN", "Perfil importado", p);
                                        }
                                    }
                                }
                            }

                            Repeater {
                                model: settingsWin.vpnList
                                delegate: Rectangle {
                                    required property var modelData
                                    width: parent.width
                                    height: 48
                                    radius: 12
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: modelData.active ? Theme.accent : Theme.borderSubtle
                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        Text {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "󰒃  " + modelData.name + " (" + modelData.type + ")"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        Row {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 6
                                            Rectangle {
                                                width: 88
                                                height: 26
                                                radius: 11
                                                color: modelData.active ? "#34d399" : Theme.accent
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.active ? "Desconectar" : "Conectar"
                                                    color: "#090d16"
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 10
                                                    font.bold: true
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Quickshell.execDetached(["nmcli", "con", modelData.active ? "down" : "up", modelData.name]);
                                                        vpnProc.running = true;
                                                    }
                                                }
                                            }
                                            Rectangle {
                                                width: 26
                                                height: 26
                                                radius: 11
                                                color: Qt.rgba(244 / 255, 63 / 255, 94 / 255, 0.25)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰅖"
                                                    color: "#fda4af"
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 11
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Quickshell.execDetached(["nmcli", "con", "delete", modelData.name]);
                                                        vpnProc.running = true;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // --- BLUETOOTH INTEGRADO ---
                            SettingToggleCard {
                                iconGlyph: "󰂯"
                                titleText: "Adaptador Bluetooth"
                                subtitleText: Theme.hasBluetooth ? ("Estado: " + Theme.btStatus) : "Sin adaptador Bluetooth hardware"
                                checked: Theme.btEnabled
                                onToggled: function(nv) {
                                    Theme.btEnabled = nv;
                                    Quickshell.execDetached(["bluetoothctl", "power", nv ? "on" : "off"]);
                                }
                            }

                            Item {
                                width: parent.width
                                height: 28
                                Text {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Dispositivos Bluetooth"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: btScLbl.implicitWidth + 20
                                    height: 26
                                    radius: 13
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Text {
                                        id: btScLbl
                                        anchors.centerIn: parent
                                        text: settingsWin.btScanning ? "Buscando..." : "󰂰  Buscar Dispositivos"
                                        color: Theme.accentLight
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            settingsWin.btScanning = true;
                                            btScanProc.running = true;
                                        }
                                    }
                                }
                            }

                            Repeater {
                                model: settingsWin.btDevices
                                delegate: Rectangle {
                                    required property var modelData
                                    width: parent.width
                                    height: 46
                                    radius: 12
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        Text {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "󰂯  " + modelData.name + " (" + modelData.mac + ")"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                        }
                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 82
                                            height: 26
                                            radius: 11
                                            color: Theme.accent
                                            Text {
                                                anchors.centerIn: parent
                                                text: "Conectar"
                                                color: "#090d16"
                                                font.family: Theme.fontSans
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Quickshell.execDetached(["bash", "-c", "bluetoothctl pair '" + modelData.mac + "' 2>/dev/null || true; bluetoothctl trust '" + modelData.mac + "' 2>/dev/null || true; bluetoothctl connect '" + modelData.mac + "'"]);
                                                    Theme.notify("Bluetooth", "Conectando...", modelData.name);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 12. AUDIO Y MEDIA
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "audio"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰕾  Audio PipeWire y Media"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Text {
                                text: "Volumen Maestro (" + (Theme.muted ? "Silenciado" : Theme.volumePct + "%") + ")"
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                            PillSlider {
                                width: parent.width
                                iconGlyph: Theme.muted ? "󰝟" : "󰕾"
                                minValue: 0
                                maxValue: 100
                                value: Theme.volumePct
                                onMoved: function(nv) {
                                    Theme.volumePct = nv;
                                    Theme.muted = (nv === 0);
                                    Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (nv / 100.0).toFixed(2)]);
                                }
                            }

                            SettingToggleCard {
                                iconGlyph: "󰝟"
                                titleText: "Silenciar Salida de Audio"
                                subtitleText: Theme.hasAudioSink ? "PipeWire Sink predeterminado activo" : "Sin dispositivo de salida detectado"
                                checked: Theme.muted
                                onToggled: function(nv) {
                                    Theme.muted = nv;
                                    Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", nv ? "1" : "0"]);
                                }
                            }

                            Rectangle {
                                width: pavuLbl.implicitWidth + 28
                                height: 36
                                radius: 14
                                color: Theme.accent
                                Text {
                                    id: pavuLbl
                                    anchors.centerIn: parent
                                    text: "󰓃  Abrir Mezclador Avanzado (pavucontrol)"
                                    color: "#090d16"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.settingsOpen = false;
                                        Quickshell.execDetached(["pavucontrol"]);
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 13. ATAJOS DE TECLADO
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "keybinds"
                            width: parent.width
                            spacing: 12

                            Text {
                                text: "󰌌  Atajos de Teclado (Aphelio Wayland)"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Repeater {
                                model: [
                                    { key: "Super",           desc: "Abrir Lanzador de Aplicaciones" },
                                    { key: "Super + T",       desc: "Abrir Terminal Kitty" },
                                    { key: "Super + E",       desc: "Abrir Gestor de Archivos Dolphin" },
                                    { key: "Super + M",       desc: "Abrir Opciones / Ajustes del Sistema" },
                                    { key: "Super + W",       desc: "Abrir Carrusel de Wallpapers" },
                                    { key: "Super + Z",       desc: "Abrir Snap Layouts (Multitarea)" },
                                    { key: "Alt + Tab",       desc: "Vista de Tareas (Mosaico de Ventanas)" },
                                    { key: "Super + L",       desc: "Bloquear Pantalla" },
                                    { key: "Super + 1..5",    desc: "Cambiar entre Espacios de Trabajo" },
                                    { key: "Super + Q",       desc: "Cerrar Ventana Activa" },
                                    { key: "Print",           desc: "Capturar Pantalla" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: parent.width
                                    height: 44
                                    radius: 12
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        Text {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.desc
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 12
                                        }
                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: kbTxt.implicitWidth + 18
                                            height: 24
                                            radius: 8
                                            color: Theme.accentSoft
                                            Text {
                                                id: kbTxt
                                                anchors.centerIn: parent
                                                text: modelData.key
                                                color: Theme.accentLight
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: edRcLbl.implicitWidth + 26
                                height: 36
                                radius: 14
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle
                                Text {
                                    id: edRcLbl
                                    anchors.centerIn: parent
                                    text: "󰌌  Editar Atajos en rc.xml (Kate)"
                                    color: Theme.accentLight
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.settingsOpen = false;
                                        Quickshell.execDetached(["kate", Quickshell.env("HOME") + "/.config/aphelio/labwc/rc.xml"]);
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 13b. SHELL (ESTILO NOCTALIA COMPLETO)
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "shell"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰒋  Shell"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Flow {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [
                                        { id: "general", label: "General" },
                                        { id: "kbd",     label: "Distribución del teclado" },
                                        { id: "clip",    label: "Portapapeles" },
                                        { id: "presets", label: "Perfiles de diseño" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: settingsWin.shellSubTab === modelData.id
                                        height: 30
                                        width: shLbl.implicitWidth + 20
                                        radius: 10
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            id: shLbl
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWin.shellSubTab = modelData.id
                                        }
                                    }
                                }
                            }

                            // Shell -> General
                            Column {
                                visible: settingsWin.shellSubTab === "general"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Ruta del Avatar"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                Rectangle {
                                    width: parent.width
                                    height: 38
                                    radius: 12
                                    color: Qt.rgba(1, 1, 1, 0.06)
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    TextInput {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        verticalAlignment: Text.AlignVCenter
                                        text: Theme.shellAvatarPath
                                        color: Theme.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        onEditingFinished: {
                                            Theme.shellAvatarPath = text;
                                            Theme.settingsChanged();
                                        }
                                    }
                                }

                                SettingToggleCard {
                                    iconGlyph: "󰀄"
                                    titleText: "Avatar Circular"
                                    subtitleText: "Usa avatares circulares en el perfil y Centro de Control"
                                    checked: Theme.shellCircularAvatar
                                    onToggled: function(nv) {
                                        Theme.shellCircularAvatar = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Rectangle {
                                    width: rldLbl.implicitWidth + 28
                                    height: 38
                                    radius: 14
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Text {
                                        id: rldLbl
                                        anchors.centerIn: parent
                                        text: "󰑓  Abrir settings.json en Kate"
                                        color: Theme.accentLight
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Theme.settingsOpen = false;
                                            Quickshell.execDetached(["kate", Quickshell.env("HOME") + "/.config/aphelio/settings.json"]);
                                        }
                                    }
                                }
                            }

                            // Shell -> Distribución del teclado
                            Column {
                                visible: settingsWin.shellSubTab === "kbd"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Distribución del Teclado (" + Theme.kbdLayout + ")"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { id: "latam", label: "Español (Latinoamérica)" },
                                            { id: "es",    label: "Español (España)" },
                                            { id: "us",    label: "English (US)" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool act: Theme.kbdLayout === modelData.id
                                            width: (parent.width - 20) / 3
                                            height: 38
                                            radius: 12
                                            color: act ? Theme.accent : Theme.cardBg
                                            border.width: 1
                                            border.color: act ? "transparent" : Theme.borderSubtle
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: act ? "#090d16" : Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Theme.kbdLayout = modelData.id;
                                                    Theme.settingsChanged();
                                                    Quickshell.execDetached([
                                                        "bash", "-c",
                                                        "mkdir -p \"$HOME/.config/aphelio/labwc\"; "
                                                        + "ENVF=\"$HOME/.config/aphelio/labwc/environment\"; "
                                                        + "touch \"$ENVF\"; "
                                                        + "grep -q '^XKB_DEFAULT_LAYOUT=' \"$ENVF\" && sed -i 's|^XKB_DEFAULT_LAYOUT=.*|XKB_DEFAULT_LAYOUT=" + modelData.id + "|' \"$ENVF\" || echo 'XKB_DEFAULT_LAYOUT=" + modelData.id + "' >> \"$ENVF\"; "
                                                        + "LABWC_PID=\"${LABWC_PID:-$(pgrep -x labwc | head -n1)}\" labwc --reconfigure || true"
                                                    ]);
                                                    Theme.notify("Teclado", "Distribución: " + modelData.label, "Aplicado en Labwc (latam/es/us).");
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Shell -> Portapapeles
                            Column {
                                visible: settingsWin.shellSubTab === "clip"
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "Tamaño del Historial de Portapapeles (" + Theme.clipHistorySize + " entradas)"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                }
                                PillSlider {
                                    width: parent.width
                                    iconGlyph: "󰆏"
                                    minValue: 20
                                    maxValue: 200
                                    value: Theme.clipHistorySize
                                    onMoved: function(nv) {
                                        Theme.clipHistorySize = nv;
                                        Theme.settingsChanged();
                                    }
                                }

                                Rectangle {
                                    width: clrClipLbl.implicitWidth + 26
                                    height: 36
                                    radius: 14
                                    color: Qt.rgba(244 / 255, 63 / 255, 94 / 255, 0.22)
                                    border.width: 1
                                    border.color: "#f43f5e"
                                    Text {
                                        id: clrClipLbl
                                        anchors.centerIn: parent
                                        text: "󰃢  Limpiar Portapapeles Ahora"
                                        color: "#fda4af"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Quickshell.execDetached(["wl-copy", "--clear"]);
                                            Theme.notify("Portapapeles", "Limpiado", "Contenido del portapapeles borrado.");
                                        }
                                    }
                                }
                            }

                            // Shell -> Perfiles de diseño
                            Column {
                                visible: settingsWin.shellSubTab === "presets"
                                width: parent.width
                                spacing: 12

                                Row {
                                    width: parent.width
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { id: "noctalia", title: "Noctalia Gota",  sub: "Dock cóncavo + Barra Gota" },
                                            { id: "islands",  title: "Aphelio Islas",  sub: "Pills flotantes + Dock pill" },
                                            { id: "minimal",  title: "Minimalista",    sub: "Autohide + Dock compacto" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: (parent.width - 20) / 3
                                            height: 68
                                            radius: 14
                                            color: Theme.cardBg
                                            border.width: 1
                                            border.color: Theme.borderSubtle
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: 3
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.title
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.sub
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 9
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.id === "noctalia") {
                                                        Theme.barStyle = "drop";
                                                        Theme.barAutohide = false;
                                                        Theme.dockStyle = "drop";
                                                        Theme.dockConcave = true;
                                                        Theme.dockMargin = 0;
                                                        Theme.dockIconSize = 32;
                                                        Theme.dockBorderWidth = 0.0;
                                                    } else if (modelData.id === "islands") {
                                                        Theme.barStyle = "pills";
                                                        Theme.barAutohide = false;
                                                        Theme.dockStyle = "pill";
                                                        Theme.dockConcave = false;
                                                        Theme.dockMargin = 10;
                                                        Theme.dockIconSize = 38;
                                                        Theme.dockBorderWidth = 1.0;
                                                    } else {
                                                        Theme.barStyle = "floating";
                                                        Theme.barAutohide = true;
                                                        Theme.dockStyle = "pill";
                                                        Theme.dockMode = "hidden";
                                                        Theme.dockConcave = false;
                                                        Theme.dockMargin = 8;
                                                        Theme.dockIconSize = 30;
                                                    }
                                                    Theme.settingsChanged();
                                                    Theme.notify("Shell", "Perfil aplicado: " + modelData.title, "Diseño actualizado en vivo.");
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 14. SISTEMA Y ENERGÍA
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "system"
                            width: parent.width
                            spacing: 14

                            Text {
                                text: "󰒓  Sistema, Hardware y Energía"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                            }

                            // Selector de Compositor Wayland con transición Big Bang
                            Rectangle {
                                width: parent.width
                                height: 126
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 10

                                    Item {
                                        width: parent.width; height: 20
                                        Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: "󰕮  Modo de Escritorio (Compositor Wayland)"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true }
                                        Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "Activo: " + Theme.activeCompositor.toUpperCase(); color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 10 }
                                    }

                                    Row {
                                        width: parent.width
                                        spacing: 10
                                        Repeater {
                                            model: [
                                                { id: "labwc",    title: "Estilo Windows (Labwc)", sub: "Ventanas flotantes y acople" },
                                                { id: "niri",     title: "Carrusel 2D (Niri)",     sub: "Lados + arriba/abajo 2D" },
                                                { id: "hyprland", title: "Mosaico (Hyprland)",     sub: "Cuadrícula dinámica rápida" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool act: Theme.activeCompositor === modelData.id
                                                width: (parent.width - 20) / 3
                                                height: 64
                                                radius: 14
                                                color: act ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.04)
                                                border.width: act ? 1.5 : 1
                                                border.color: act ? Theme.accent : Theme.borderSubtle

                                                Column {
                                                    anchors.centerIn: parent
                                                    width: parent.width - 14
                                                    spacing: 3
                                                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: modelData.title; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: modelData.sub; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 10 }
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Theme.switchCompositorRequested(modelData.id)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 10
                                Repeater {
                                    model: [
                                        { id: "power-saver", label: "Ahorro" },
                                        { id: "balanced",    label: "Balanceado" },
                                        { id: "performance", label: "Turbo Gaming" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: Theme.powerProfile === modelData.id
                                        width: (parent.width - 20) / 3
                                        height: 38
                                        radius: 14
                                        color: act ? Theme.accent : Theme.cardBg
                                        border.width: 1
                                        border.color: act ? "transparent" : Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.powerProfile = modelData.id;
                                                Theme.turboActive = (modelData.id === "performance");
                                                Theme.settingsChanged();
                                                Quickshell.execDetached(["bash", "-c", "powerprofilesctl set '" + modelData.id + "' 2>/dev/null || true"]);
                                                Theme.notify("Rendimiento CPU", "Perfil: " + modelData.label, "Perfil actualizado.");
                                            }
                                        }
                                    }
                                }
                            }

                            Grid {
                                width: parent.width
                                columns: 2
                                columnSpacing: 10
                                rowSpacing: 10
                                Repeater {
                                    model: [
                                        { icon: "󰍛", title: "Procesador",       val: Theme.cpuModel + " (" + Theme.cpuPct + "%)" },
                                        { icon: "󰘚", title: "Memoria RAM",      val: Theme.ramUsed + " (" + Theme.ramPct + "%)" },
                                        { icon: "󰋊", title: "Almacenamiento /", val: settingsWin.diskInfo },
                                        { icon: "󰢮", title: "Gráficos GPU",     val: Theme.gpuModel }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: (parent.width - 10) / 2
                                        height: 58
                                        radius: 14
                                        color: Theme.cardBg
                                        border.width: 1
                                        border.color: Theme.borderSubtle
                                        Row {
                                            anchors.fill: parent
                                            anchors.margins: 12
                                            spacing: 10
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modelData.icon
                                                color: Theme.accentLight
                                                font.family: Theme.fontMono
                                                font.pixelSize: 18
                                            }
                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - 30
                                                Text {
                                                    text: modelData.title
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 10
                                                }
                                                Text {
                                                    width: parent.width
                                                    text: modelData.val
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Row {
                                spacing: 10
                                Rectangle {
                                    width: hwTxt.implicitWidth + 26
                                    height: 36
                                    radius: 14
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Text {
                                        id: hwTxt
                                        anchors.centerIn: parent
                                        text: "󰍛  Detectar Drivers (Aphelio Doctor)"
                                        color: Theme.accent
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Theme.settingsOpen = false;
                                            Quickshell.execDetached(["kitty", "-e", "bash", "-c", "sudo aphelio-hw-detect --force; echo ''; read -p 'Presiona Enter para cerrar...'"]);
                                        }
                                    }
                                }
                                Rectangle {
                                    width: btopCfgTxt.implicitWidth + 26
                                    height: 36
                                    radius: 14
                                    color: Theme.cardBg
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    Text {
                                        id: btopCfgTxt
                                        anchors.centerIn: parent
                                        text: "󰄪  Monitor btop"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Theme.settingsOpen = false;
                                            Quickshell.execDetached(["kitty", "-e", "btop"]);
                                        }
                                    }
                                }
                            }
                        }

                        // ==========================================
                        // 15. ACERCA DE APHELIO
                        // ==========================================
                        Column {
                            visible: settingsWin.section === "about"
                            width: parent.width
                            spacing: 14

                            Row {
                                spacing: 14
                                Rectangle {
                                    width: 60
                                    height: 60
                                    radius: 20
                                    color: Theme.accentSoft
                                    border.width: 1
                                    border.color: Theme.accent
                                    IconImage {
                                        anchors.centerIn: parent
                                        source: "file:///usr/share/aphelio/assets/aphelio-icon-256.png"
                                        implicitSize: 40
                                        mipmap: true
                                    }
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    Text {
                                        text: "Aphelio OS — Quickshell + Wayland"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 16
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Arch Linux Base • Kernel Propio Aphelio • Labwc (wlroots)"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                    }
                                    Text {
                                        text: "Kernel: " + settingsWin.kernelRelease + " • Uptime: " + settingsWin.uptimeStr
                                        color: Theme.accentLight
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                    }
                                }
                            }

                            Rectangle { width: parent.width; height: 1; color: Theme.borderSubtle }

                            Grid {
                                width: parent.width
                                columns: 2
                                columnSpacing: 10
                                rowSpacing: 10
                                Repeater {
                                    model: [
                                        { icon: "󰦝", title: "Firewall UFW",   sub: Theme.ufwActive ? "Activo" : "Inactivo", ok: Theme.ufwActive },
                                        { icon: "󰕾", title: "Audio PipeWire", sub: Theme.hasAudioSink ? (Theme.muted ? "Silenciado" : Theme.volumePct + "%") : "Sin sink", ok: Theme.hasAudioSink },
                                        { icon: "󰈀", title: "Conectividad",   sub: Theme.wifiSsid, ok: Theme.wifiEnabled },
                                        { icon: "󰂯", title: "Bluetooth",      sub: Theme.hasBluetooth ? (Theme.btEnabled ? Theme.btStatus : "Apagado") : "Sin adaptador", ok: Theme.hasBluetooth }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: (parent.width - 10) / 2
                                        height: 58
                                        radius: 14
                                        color: Theme.cardBg
                                        border.width: 1
                                        border.color: modelData.ok ? Theme.accentGlow : Theme.borderSubtle
                                        Row {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 10
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 32
                                                height: 32
                                                radius: 10
                                                color: modelData.ok ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.06)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.icon
                                                    color: modelData.ok ? Theme.accent : Theme.textMuted
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 15
                                                }
                                            }
                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - 44
                                                Text {
                                                    width: parent.width
                                                    text: modelData.title
                                                    color: Theme.textPrimary
                                                    font.family: Theme.fontSans
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    width: parent.width
                                                    text: modelData.sub
                                                    color: modelData.ok ? "#34d399" : Theme.textMuted
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Pestañita emergente: Círculo de colores HSV personalizado
        Rectangle {
            visible: settingsWin.colorWheelOpen
            anchors.fill: parent
            radius: settingsPanel.radius
            color: Qt.rgba(0, 0, 0, 0.52)
            MouseArea { anchors.fill: parent; onClicked: settingsWin.colorWheelOpen = false }

            Rectangle {
                anchors.centerIn: parent
                width: 286
                height: 360
                radius: 16
                color: Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.04), Math.min(1, Theme.surfaceBase.g + 0.04), Math.min(1, Theme.surfaceBase.b + 0.05), 0.99)
                border.width: 1
                border.color: Theme.accent

                MouseArea { anchors.fill: parent }

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    Item {
                        width: parent.width; height: 24
                        Text {
                            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                            text: "Círculo de colores (" + (settingsWin.colorWheelTarget === "accent" ? "Acento" : (settingsWin.colorWheelTarget === "menu" ? "Menús" : (settingsWin.colorWheelTarget === "bar" ? "Barra" : "Dock"))) + ")"
                            color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true
                        }
                        Rectangle {
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            width: 22; height: 22; radius: 6; color: Qt.rgba(1, 1, 1, 0.08)
                            Text { anchors.centerIn: parent; text: "✕"; color: Theme.textPrimary; font.pixelSize: 10 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: settingsWin.colorWheelOpen = false }
                        }
                    }

                    // Anillo de tono (Hue) + Cuadrado S/V interior
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 224
                        height: 224

                        Canvas {
                            id: hueRingCanvas
                            anchors.fill: parent
                            onVisibleChanged: if (visible) requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                const cx = width / 2, cy = height / 2;
                                const rOut = width / 2 - 2, rIn = rOut - 22;
                                for (let deg = 0; deg < 360; deg++) {
                                    const a1 = (deg - 0.8) * Math.PI / 180;
                                    const a2 = (deg + 0.8) * Math.PI / 180;
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, rOut, a1, a2);
                                    ctx.arc(cx, cy, rIn, a2, a1, true);
                                    ctx.closePath();
                                    ctx.fillStyle = Qt.hsva(deg / 360.0, 1.0, 1.0, 1.0);
                                    ctx.fill();
                                }
                            }
                        }

                        // Indicador de tono en el anillo
                        Rectangle {
                            readonly property real ang: settingsWin.cwH * Math.PI * 2
                            readonly property real rMid: 224 / 2 - 13
                            x: 112 + Math.cos(ang) * rMid - 6
                            y: 112 + Math.sin(ang) * rMid - 6
                            width: 12; height: 12; radius: 6
                            color: Qt.hsva(settingsWin.cwH, 1.0, 1.0, 1.0)
                            border.width: 2; border.color: "#ffffff"
                        }

                        MouseArea {
                            anchors.fill: parent
                            function pickHue(mx, my) {
                                const dx = mx - 112, dy = my - 112;
                                const dist = Math.sqrt(dx * dx + dy * dy);
                                if (dist < 76) return false;
                                let a = Math.atan2(dy, dx) / (Math.PI * 2);
                                if (a < 0) a += 1.0;
                                settingsWin.cwH = a;
                                return true;
                            }
                            onPressed: function(m) { if (!pickHue(m.x, m.y)) m.accepted = false; }
                            onPositionChanged: function(m) { if (pressed) pickHue(m.x, m.y); }
                        }

                        // Cuadrado S/V central
                        Item {
                            id: svSquare
                            anchors.centerIn: parent
                            width: 120
                            height: 120

                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#ffffff" }
                                    GradientStop { position: 1.0; color: Qt.hsva(settingsWin.cwH, 1.0, 1.0, 1.0) }
                                }
                            }
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 1.0; color: "#000000" }
                                }
                            }
                            Rectangle {
                                x: Math.max(0, Math.min(svSquare.width - 10, settingsWin.cwS * svSquare.width - 5))
                                y: Math.max(0, Math.min(svSquare.height - 10, (1.0 - settingsWin.cwV) * svSquare.height - 5))
                                width: 10; height: 10; radius: 5
                                color: "transparent"; border.width: 2; border.color: "#ffffff"
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.CrossCursor
                                function pickSV(mx, my) {
                                    settingsWin.cwS = Math.max(0, Math.min(1, mx / width));
                                    settingsWin.cwV = Math.max(0, Math.min(1, 1.0 - my / height));
                                }
                                onPressed: function(m) { pickSV(m.x, m.y); }
                                onPositionChanged: function(m) { if (pressed) pickSV(m.x, m.y); }
                            }
                        }
                    }

                    // Vista previa + HEX + HSV + Aplicar
                    Row {
                        width: parent.width
                        spacing: 10
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32; height: 32; radius: 16
                            color: settingsWin.cwColor
                            border.width: 2; border.color: "#ffffff"
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 122
                            spacing: 1
                            Text { text: settingsWin.cwColor.toString().toUpperCase(); color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true }
                            Text { text: "H " + Math.round(settingsWin.cwH * 360) + "  S " + Math.round(settingsWin.cwS * 100) + "  V " + Math.round(settingsWin.cwV * 100); color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 9 }
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 70; height: 30; radius: 10; color: Theme.accent
                            Text { anchors.centerIn: parent; text: "Aplicar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: { settingsWin.applyColorWheel(); settingsWin.colorWheelOpen = false; }
                            }
                        }
                    }
                }
            }
        }
    }
}

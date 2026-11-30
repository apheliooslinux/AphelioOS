import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

PanelWindow {
    id: ccWin

    visible: panelBgRect.opacity > 0.01 || Theme.ccOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aphelio-control-center"

    required property ListModel notifModel

    property string activeDrawer: ""
    property bool ufwTargetState: Theme.ufwActive
    property int eqPhase: 0
    property bool clearingAllNotifs: false
    readonly property var player: (Mpris.players.values.length > 0) ? Mpris.players.values[0] : null
    readonly property string trackTitle: player && player.trackTitle ? player.trackTitle : "Sin reproducción"
    readonly property string trackArtist: player && (player.trackArtist || player.identity) ? (player.trackArtist || player.identity) : "Ningún reproductor activo"
    readonly property bool isPlaying: player ? player.isPlaying : false

    property string clockTimeStr: ""
    property string clockSecStr: ""
    property string clockDateStr: ""

    function updateClock() {
        const d = new Date();
        const hh = String(d.getHours()).padStart(2, "0");
        const mm = String(d.getMinutes()).padStart(2, "0");
        const ss = String(d.getSeconds()).padStart(2, "0");
        const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
        const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
        clockTimeStr = hh + ":" + mm;
        clockSecStr = ss;
        clockDateStr = days[d.getDay()] + " " + d.getDate() + " " + months[d.getMonth()];
    }

    Component.onCompleted: updateClock()

    Timer {
        interval: 1000
        repeat: true
        running: Theme.ccOpen
        onTriggered: ccWin.updateClock()
    }

    ListModel { id: wifiListModel }
    ListModel { id: btListModel }

    function runCmd(args) {
        Quickshell.execDetached(args);
    }

    function isToggleActive(id) {
        if (id === "awake") return Theme.awakeActive;
        if (id === "night") return Theme.nightLightActive;
        if (id === "mute") return Theme.muted;
        if (id === "plane") return Theme.airplaneActive;
        if (id === "rec") return Theme.recordingActive;
        if (id === "turbo") return Theme.turboActive;
        if (id === "game") return Theme.gameModeActive;
        return false;
    }

    function handleQuickToggle(id) {
        if (id === "awake") {
            Theme.awakeActive = !Theme.awakeActive;
            if (Theme.awakeActive) {
                runCmd(["systemd-inhibit", "--what=idle", "--who=AphelioShell", "--why=aphelio-awake-inhibit", "sleep", "86400"]);
                Theme.notify("Energía", "Modo Despierto activo", "Suspensión automática inhibida.");
            } else {
                runCmd(["pkill", "-f", "[a]phelio-awake-inhibit"]);
                Theme.notify("Energía", "Modo Despierto desactivado", "Suspensión automática restaurada.");
            }
        } else if (id === "night") {
            Theme.nightLightActive = !Theme.nightLightActive;
            runCmd(Theme.nightLightActive
                ? ["bash", "-c", "pkill -x wlsunset 2>/dev/null; pkill -x hyprsunset 2>/dev/null; if command -v wlsunset >/dev/null; then setsid wlsunset -T 4500 -t 4200 </dev/null >/dev/null 2>&1 & elif command -v hyprsunset >/dev/null; then setsid hyprsunset -t 4200 </dev/null >/dev/null 2>&1 & fi"]
                : ["bash", "-c", "pkill -x wlsunset 2>/dev/null; pkill -x hyprsunset 2>/dev/null || true"]);
            Theme.notify("Luz Nocturna", Theme.nightLightActive ? "Luz Noche activada (4200K)" : "Luz Noche desactivada", "Filtro cálido de pantalla actualizado.");
        } else if (id === "mute") {
            Theme.muted = !Theme.muted;
            runCmd(["bash", "-c", "wpctl set-mute @DEFAULT_AUDIO_SINK@ " + (Theme.muted ? "1" : "0") + " 2>/dev/null || true"]);
            Theme.notify("Audio", Theme.muted ? "Audio silenciado" : "Audio activado", Theme.hasAudioSink ? "Salida principal actualizada." : "Sin dispositivo de audio detectado.");
        } else if (id === "plane") {
            Theme.airplaneActive = !Theme.airplaneActive;
            Theme.wifiEnabled = !Theme.airplaneActive;
            runCmd(["bash", "-c", "nmcli networking " + (Theme.airplaneActive ? "off" : "on") + " 2>/dev/null; nmcli radio all " + (Theme.airplaneActive ? "off" : "on") + " 2>/dev/null || true"]);
            Theme.notify("Conectividad", Theme.airplaneActive ? "Modo Avión activado" : "Modo Avión desactivado", Theme.airplaneActive ? "Conectividad de red desconectada." : "Conectividad de red restaurada.");
        } else if (id === "snip") {
            Theme.ccOpen = false;
            runCmd(["bash", "-c", "sleep 0.28 && mkdir -p \"$HOME/Imágenes/Capturas\" && FILE=\"$HOME/Imágenes/Capturas/aphelio-$(date +%Y%m%d-%H%M%S).png\" && GEOM=\"$(slurp)\" && [ -n \"$GEOM\" ] && grim -g \"$GEOM\" \"$FILE\" && (wl-copy < \"$FILE\" 2>/dev/null || true) && notify-send -a 'Aphelio Captura' 'Captura guardada' \"$(basename \"$FILE\") copiada al portapapeles\""]);
        } else if (id === "rec") {
            Theme.recordingActive = !Theme.recordingActive;
            if (Theme.recordingActive) {
                Theme.ccOpen = false;
                runCmd(["bash", "-c", "mkdir -p \"$HOME/Vídeos/Grabaciones\" && FILE=\"$HOME/Vídeos/Grabaciones/aphelio-$(date +%Y%m%d-%H%M%S).mp4\" && notify-send -a 'Aphelio Grabación' 'Grabación iniciada' \"$(basename \"$FILE\")\" && wf-recorder -f \"$FILE\""]);
            } else {
                runCmd(["bash", "-c", "pkill -INT -x wf-recorder 2>/dev/null || true; notify-send -a 'Aphelio Grabación' 'Grabación guardada' 'Guardada en ~/Vídeos/Grabaciones'"]);
            }
        } else if (id === "turbo") {
            Theme.turboActive = !Theme.turboActive;
            Theme.powerProfile = Theme.turboActive ? "performance" : "balanced";
            Theme.settingsChanged();
            runCmd(["bash", "-c", "powerprofilesctl set " + Theme.powerProfile + " 2>/dev/null || true"]);
            Theme.notify("Rendimiento CPU", Theme.turboActive ? "Turbo CPU activado" : "Perfil Balanceado", Theme.hasPerformanceProfile ? "Perfil de energía aplicado." : "Modo Turbo lógico activo (VM sin perfil performance de hardware).");
        } else if (id === "game") {
            Theme.gameModeActive = !Theme.gameModeActive;
            if (Theme.gameModeActive) {
                Theme.turboActive = true;
                Theme.powerProfile = "performance";
                Theme.dndActive = true;
                Theme.animScale = 0.4;
                runCmd(["bash", "-c", "sudo -n /usr/local/bin/aphelio-gamemode on 2>/dev/null || /usr/local/bin/aphelio-gamemode on 2>/dev/null || powerprofilesctl set performance 2>/dev/null || true"]);
                Theme.showOsd("󰊗", "Modo Juego", 100);
                Theme.notify("Modo Juego", "Modo Juego activado", "Prioridad máxima en juegos, CPU/GPU en performance y notificaciones silenciadas.");
            } else {
                Theme.turboActive = false;
                Theme.powerProfile = "balanced";
                Theme.dndActive = false;
                Theme.animScale = 1.0;
                runCmd(["bash", "-c", "sudo -n /usr/local/bin/aphelio-gamemode off 2>/dev/null || /usr/local/bin/aphelio-gamemode off 2>/dev/null || powerprofilesctl set balanced 2>/dev/null || true"]);
                Theme.showOsd("󰊗", "Modo Juego desactivado", 50);
                Theme.notify("Modo Juego", "Modo Juego desactivado", "Perfil balanceado y animaciones restauradas.");
            }
            Theme.settingsChanged();
        }
    }

    Process {
        id: ufwRefreshProc
        command: ["bash", "-c", "sudo -n ufw status 2>/dev/null | grep -qi 'Status: active' && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                const active = (text.trim() === "1");
                Theme.ufwActive = active;
                Theme.notify("Aphelio Shield", active ? "Firewall UFW Activado" : "Firewall UFW Desactivado", active ? "Protección UFW activa en segundo plano." : "Firewall UFW detenido temporalmente.");
            }
        }
    }

    Process {
        id: ufwToggleProc
        onExited: function() {
            ufwRefreshProc.running = true;
        }
    }

    Process {
        id: wifiScanProc
        command: [
            "bash", "-c",
            "if nmcli -t -f TYPE device 2>/dev/null | grep -qx wifi; then "
            + "nmcli -t -f IN-USE,SSID,SIGNAL dev wifi list 2>/dev/null | head -n 5 | awk -F: 'NF>=3 && $2!=\"\" {printf \"WIFI|%s|%s|%s%%\\n\", ($1==\"*\"?\"1\":\"0\"), $2, $3}'; "
            + "fi; "
            + "nmcli -t -f ACTIVE,NAME,TYPE connection show 2>/dev/null | grep -v ':loopback$' | head -n 4 | awk -F: '{printf \"CONN|%s|%s|%s\\n\", ($1==\"yes\"?\"1\":\"0\"), $2, ($3 ~ /wireless|wifi/ ? \"Wi-Fi\" : ($3 ~ /ethernet/ ? \"LAN\" : $3))}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                wifiListModel.clear();
                const lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i].trim();
                    if (!ln) continue;
                    const p = ln.split("|");
                    if (p.length >= 4 && p[2]) {
                        wifiListModel.append({
                            inUse: (p[1] === "1"),
                            ssid: p[2],
                            sig: p[3],
                            action: (p[0] === "WIFI" ? "wifi" : "conn")
                        });
                    }
                }
                wifiListModel.append({
                    inUse: false,
                    ssid: "Configurar Red...",
                    sig: "GUI",
                    action: "editor"
                });
            }
        }
    }

    Process {
        id: btScanProc
        command: ["bash", "-c", "if [ -n \"$(ls -A /sys/class/bluetooth 2>/dev/null)\" ]; then timeout 2 bluetoothctl devices 2>/dev/null | head -n 6; else echo 'NO_ADAPTER'; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                btListModel.clear();
                const lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i].trim();
                    if (ln === "NO_ADAPTER") {
                        btListModel.append({ mac: "", devName: "Sin adaptador Bluetooth detectado" });
                        return;
                    }
                    if (ln.startsWith("Device ")) {
                        const rest = ln.slice(7);
                        const sp = rest.indexOf(" ");
                        if (sp > 0) {
                            btListModel.append({ mac: rest.slice(0, sp), devName: rest.slice(sp + 1) });
                        }
                    }
                }
                if (btListModel.count === 0) {
                    btListModel.append({ mac: "", devName: "Sin dispositivos emparejados" });
                }
            }
        }
    }

    onVisibleChanged: {
        if (!visible) {
            activeDrawer = "";
            clearingAllNotifs = false;
        }
    }

    Timer {
        id: clearAllTimer
        interval: 240
        repeat: false
        onTriggered: {
            ccWin.notifModel.clear();
            ccWin.clearingAllNotifs = false;
        }
    }

    Timer {
        interval: 180
        running: ccWin.isPlaying && Theme.ccOpen
        repeat: true
        onTriggered: ccWin.eqPhase = (ccWin.eqPhase + 1) % 6
    }

    // Clic fuera del panel cierra el Centro de Control
    MouseArea {
        anchors.fill: parent
        onClicked: Theme.closePopovers()
    }

    Rectangle {
        id: panelBgRect
        readonly property bool isBottomMode: Theme.barPosition === "bottom"
        readonly property bool isWinSimple: Theme.layoutProfile === "windows"
        anchors.top: isWinSimple ? undefined : (isBottomMode ? parent.top : parent.top)
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.topMargin: isBottomMode ? 14 : 54
        anchors.rightMargin: 12
        anchors.bottomMargin: isBottomMode ? (Theme.barHeight + 10) : 12
        height: isWinSimple ? Math.min(410, parent.height - Theme.barHeight - 24) : undefined
        width: isWinSimple ? 348 : 368
        radius: isWinSimple ? 14 : Theme.radiusPanel
        color: isWinSimple ? Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.03), Math.min(1, Theme.surfaceBase.g + 0.03), Math.min(1, Theme.surfaceBase.b + 0.04), 0.98) : "transparent"
        border.width: 1
        border.color: Theme.borderSubtle
        opacity: Theme.ccOpen ? 1.0 : 0.0
        scale: Theme.ccOpen ? 1.0 : 0.95
        transform: Translate {
            x: panelBgRect.isBottomMode ? 0 : (Theme.ccOpen ? 0 : 28)
            y: panelBgRect.isBottomMode ? (Theme.ccOpen ? 0 : 28) : 0
            Behavior on x {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        FrostedGlass {
            visible: !panelBgRect.isWinSimple
            anchors.fill: parent
            panelX: panelBgRect.x
            panelY: panelBgRect.y
            screenW: ccWin.width
            screenH: ccWin.height
            cornerRadius: Theme.radiusPanel
        }

        // Evita propagar clics internos al fondo
        MouseArea {
            anchors.fill: parent
        }

        // Estrellitas sutiles lejanas en el fondo del menú
        Canvas {
            visible: !panelBgRect.isWinSimple
            anchors.fill: parent
            opacity: 0.55
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                let h = 2166136261;
                for (let i = 0; i < 36; i++) {
                    h = Math.imul(h ^ (i * 73 + 17), 16777619) >>> 0;
                    const sx = (h % 1000) / 1000.0 * width;
                    h = Math.imul(h ^ (i * 31 + 91), 16777619) >>> 0;
                    const sy = (h % 1000) / 1000.0 * height;
                    const r = (i % 5 === 0) ? 1.25 : 0.75;
                    ctx.fillStyle = (i % 7 === 0) ? "rgba(52, 211, 153, 0.55)" : "rgba(244, 244, 245, 0.35)";
                    ctx.beginPath();
                    ctx.arc(sx, sy, r, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }

        // Brillo radial sutil superior estilo Quickshell
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 88
            radius: Theme.radiusPanel
            opacity: 0.45
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.accentSoft }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Panel simple estilo Windows (Quick Settings compacto de abajo hacia arriba)
        Column {
            visible: panelBgRect.isWinSimple
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            Item {
                width: parent.width
                height: 28
                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Configuración Rápida"
                    color: Theme.textPrimary
                    font.family: Theme.fontSans
                    font.pixelSize: 13
                    font.bold: true
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 28; radius: 8
                    color: wSetH.hovered ? Theme.accentSoft : Theme.cardBg
                    Text { anchors.centerIn: parent; text: "󰒓"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 13 }
                    HoverHandler { id: wSetH }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Theme.closePopovers(); Theme.settingsOpen = true; }
                    }
                }
            }

            // Subvista de Redes Wi-Fi o Dispositivos Bluetooth dentro de Quick Settings
            Column {
                visible: ccWin.activeDrawer === "wifi" || ccWin.activeDrawer === "bt"
                width: parent.width
                height: parent.height - 40
                spacing: 8

                Row {
                    width: parent.width
                    spacing: 8
                    Rectangle {
                        width: 68; height: 26; radius: 8
                        color: wBackH.hovered ? Theme.accentSoft : Theme.cardBg
                        border.width: 1; border.color: Theme.borderSubtle
                        HoverHandler { id: wBackH }
                        Text { anchors.centerIn: parent; text: "‹ Volver"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ccWin.activeDrawer = "" }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ccWin.activeDrawer === "wifi" ? "Redes Wi-Fi disponibles" : "Dispositivos Bluetooth"
                        color: Theme.accentLight
                        font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true
                    }
                }

                ListView {
                    width: parent.width
                    height: parent.height - 36
                    clip: true
                    spacing: 5
                    model: ccWin.activeDrawer === "wifi" ? wifiListModel : btListModel
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 32
                        radius: 8
                        color: qRowH.hovered ? Theme.accentSoft : Theme.cardBg
                        border.width: 1
                        border.color: Theme.borderSubtle
                        HoverHandler { id: qRowH }
                        Text {
                            anchors.left: parent.left; anchors.right: parent.right
                            anchors.leftMargin: 10; anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: ccWin.activeDrawer === "wifi"
                                ? ((inUse ? "● " : "") + ssid + " (" + sig + ")")
                                : devName
                            color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10; elide: Text.ElideRight
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (ccWin.activeDrawer === "wifi") {
                                    if (action === "editor") ccWin.runCmd(["nm-connection-editor"]);
                                    else if (action === "wifi") {
                                        ccWin.runCmd(["nmcli", "dev", "wifi", "connect", ssid]);
                                        Theme.notify("Red Wi-Fi", "Conectando a " + ssid, "Solicitando conexión inalámbrica...");
                                    } else if (action === "conn") {
                                        ccWin.runCmd(["nmcli", "connection", inUse ? "down" : "up", ssid]);
                                        Theme.notify("Red", (inUse ? "Desconectando " : "Conectando ") + ssid, "Aplicando perfil de red...");
                                    }
                                } else if (mac.length > 0) {
                                    ccWin.runCmd(["bash", "-c", "timeout 4 bluetoothctl connect '" + mac.replace(/'/g, "'\\''") + "' 2>/dev/null || true"]);
                                    Theme.notify("Bluetooth", "Conectando dispositivo", devName);
                                }
                            }
                        }
                    }
                }
            }

            Grid {
                visible: ccWin.activeDrawer !== "wifi" && ccWin.activeDrawer !== "bt"
                width: parent.width
                columns: 3
                columnSpacing: 8
                rowSpacing: 8
                Repeater {
                    model: [
                        { id: "wifi",  glyph: Theme.wifiEnabled ? "󰤨" : "󰤭", label: "Wi-Fi",    on: Theme.wifiEnabled,      hasSub: true },
                        { id: "bt",    glyph: Theme.btEnabled ? "󰂯" : "󰂲",   label: "Bluetooth",on: Theme.btEnabled,        hasSub: true },
                        { id: "night", glyph: "󰌵", label: "Luz Noche", on: Theme.nightLightActive, hasSub: false },
                        { id: "mute",  glyph: Theme.muted ? "󰖁" : "󰕾",       label: "Silencio", on: Theme.muted,            hasSub: false },
                        { id: "plane", glyph: "󰀝", label: "Avión",     on: Theme.airplaneActive,   hasSub: false },
                        { id: "game",  glyph: "󰊗", label: "Modo Juego",on: Theme.gameModeActive,   hasSub: false }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: (parent.width - 16) / 3
                        height: 62
                        radius: 10
                        color: modelData.on ? Theme.accent : Theme.cardBg
                        border.width: 1
                        border.color: modelData.on ? "transparent" : Theme.borderSubtle
                        Column {
                            anchors.centerIn: parent
                            spacing: 4
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.glyph; color: modelData.on ? "#090d16" : Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 16 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: modelData.on ? "#090d16" : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: modelData.on }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.id === "wifi") {
                                    Theme.wifiEnabled = !Theme.wifiEnabled;
                                    ccWin.runCmd(["bash", "-c", "nmcli radio wifi " + (Theme.wifiEnabled ? "on" : "off") + " 2>/dev/null || true"]);
                                } else if (modelData.id === "bt") {
                                    Theme.btEnabled = !Theme.btEnabled;
                                    ccWin.runCmd(["bash", "-c", "bluetoothctl power " + (Theme.btEnabled ? "on" : "off") + " 2>/dev/null || true"]);
                                } else {
                                    ccWin.handleQuickToggle(modelData.id);
                                }
                            }
                        }
                        Rectangle {
                            visible: modelData.hasSub
                            anchors.top: parent.top; anchors.right: parent.right
                            anchors.topMargin: 4; anchors.rightMargin: 4
                            width: 20; height: 20; radius: 6
                            color: subArH.hovered ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(0, 0, 0, 0.12)
                            HoverHandler { id: subArH }
                            Text { anchors.centerIn: parent; text: "›"; color: modelData.on ? "#090d16" : Theme.textSecondary; font.pixelSize: 13; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ccWin.activeDrawer = modelData.id;
                                    if (modelData.id === "wifi") wifiScanProc.running = true;
                                    else btScanProc.running = true;
                                }
                            }
                        }
                    }
                }
            }

            PillSlider {
                visible: ccWin.activeDrawer !== "wifi" && ccWin.activeDrawer !== "bt"
                width: parent.width
                iconGlyph: "󰃠"
                minValue: 10
                maxValue: 100
                value: Theme.brightnessPct
                onMoved: function(nv) { Theme.brightnessPct = nv; }
            }

            PillSlider {
                visible: ccWin.activeDrawer !== "wifi" && ccWin.activeDrawer !== "bt"
                width: parent.width
                iconGlyph: Theme.muted ? "󰖁" : "󰕾"
                minValue: 0
                maxValue: 100
                value: Theme.volumePct
                onMoved: function(nv) { Theme.volumePct = nv; Theme.muted = (nv === 0); }
            }

            Rectangle {
                visible: ccWin.activeDrawer !== "wifi" && ccWin.activeDrawer !== "bt"
                width: parent.width
                height: 36
                radius: 10
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.borderSubtle
                Row {
                    anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Text { text: "󰁹"; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 14 }
                    Text { text: Theme.batteryPct; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true }
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    text: ccWin.clockTimeStr + " · " + ccWin.clockDateStr
                    color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10
                }
            }
        }

        Flickable {
            visible: !panelBgRect.isWinSimple
            anchors.fill: parent
            anchors.margins: 16
            contentWidth: width
            contentHeight: contentCol.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: contentCol
                width: parent.width
                spacing: 12

                // HEADER
                Item {
                    width: parent.width
                    height: 38

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 18
                            color: Theme.accentSoft
                            border.width: 1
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
                                text: "Aphelio Control"
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Text {
                                text: "aphelio@waylandshell"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34
                        radius: 17
                        color: cfgHover.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            color: Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 15
                        }

                        HoverHandler { id: cfgHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Theme.closePopovers();
                                Theme.settingsOpen = true;
                            }
                        }
                    }
                }

                // WIDGET RELOJ Y FECHA + PERFIL ACTIVO
                Rectangle {
                    width: parent.width
                    height: 68
                    radius: 22
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 12

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Row {
                                spacing: 5
                                Text {
                                    text: ccWin.clockTimeStr
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 25
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    anchors.baseline: parent.children[0].baseline
                                    text: ":" + ccWin.clockSecStr
                                    color: Theme.accent
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                }
                            }

                            Text {
                                text: ccWin.clockDateStr + "  ·  " + Theme.tempStr
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                            }
                        }

                        Item { width: Math.max(1, parent.width - 140 - profileCol.implicitWidth - 36); height: 1 }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(138, profileCol.implicitWidth + 22)
                            height: 34
                            radius: 17
                            color: Theme.accentSoft
                            border.width: 1
                            border.color: Theme.accentGlow

                            Row {
                                id: profileCol
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Theme.powerProfile === "performance" ? "󱐋" : (Theme.powerProfile === "power-saver" ? "󰌪" : "󰾅")
                                    color: Theme.accentLight
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Theme.powerProfile === "performance" ? "Rendimiento" : (Theme.powerProfile === "power-saver" ? "Ahorro" : "Equilibrado")
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                        }
                    }
                }

                // TOP BENTO: MEDIA CARD + RED / BLUETOOTH CAPSULES
                Row {
                    width: parent.width
                    spacing: 9

                    // Tarjeta Media (50%)
                    Rectangle {
                        width: (parent.width - 9) / 2
                        height: 122
                        radius: 22
                        color: Theme.cardBg
                        border.width: 1
                        border.color: ccWin.isPlaying ? Theme.accentGlow : Theme.borderSubtle
                        clip: true

                        Image {
                            id: ccArtBg
                            anchors.fill: parent
                            visible: status === Image.Ready
                            source: (ccWin.player && ccWin.player.trackArtUrl) ? ccWin.player.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            opacity: 0.34
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: ccArtBg.visible
                            color: Qt.rgba(8 / 255, 12 / 255, 22 / 255, 0.56)
                        }

                        Column {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            Item {
                                width: parent.width
                                height: 28

                                Row {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Rectangle {
                                        width: 28
                                        height: 28
                                        radius: 9
                                        color: Theme.accentSoft
                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰎈"
                                            color: Theme.accent
                                            font.family: Theme.fontMono
                                            font.pixelSize: 14
                                        }
                                    }
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 7
                                        height: 7
                                        radius: 4
                                        color: ccWin.isPlaying ? Theme.accent : Theme.textMuted
                                    }
                                }

                                Row {
                                    visible: ccWin.isPlaying
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 14
                                    spacing: 2
                                    Repeater {
                                        model: 4
                                        delegate: Rectangle {
                                            required property int index
                                            anchors.bottom: parent.bottom
                                            width: 3
                                            radius: 1.5
                                            color: Theme.accent
                                            height: 4 + (((ccWin.eqPhase + index * 2) % 5) * 2)
                                            Behavior on height {
                                                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                            }
                                        }
                                    }
                                }
                            }

                            Column {
                                width: parent.width
                                spacing: 1
                                Text {
                                    width: parent.width
                                    text: ccWin.trackTitle
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: ccWin.trackArtist
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 14

                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 24
                                    height: 24
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒮"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 15
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (ccWin.player) ccWin.player.previous();
                                            else {
                                                ccWin.runCmd(["playerctl", "previous"]);
                                                Theme.notify("Media", "Sin reproductor activo", "Abre un reproductor compatible con MPRIS2.");
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 28
                                    height: 28
                                    radius: 14
                                    color: playHover.hovered ? Theme.accent : Qt.rgba(1, 1, 1, 0.15)
                                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    Text {
                                        anchors.centerIn: parent
                                        text: ccWin.isPlaying ? "󰏤" : "󰐊"
                                        color: playHover.hovered ? "#090d16" : Theme.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 14
                                    }
                                    HoverHandler { id: playHover }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (ccWin.player) ccWin.player.togglePlaying();
                                            else {
                                                ccWin.runCmd(["playerctl", "play-pause"]);
                                                Theme.notify("Media", "Sin reproductor activo", "Reproduce audio o video para controlar la reproducción.");
                                            }
                                        }
                                    }
                                }

                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 24
                                    height: 24
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒭"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 15
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (ccWin.player) ccWin.player.next();
                                            else {
                                                ccWin.runCmd(["playerctl", "next"]);
                                                Theme.notify("Media", "Sin reproductor activo", "Abre un reproductor compatible con MPRIS2.");
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Cápsulas Red / Wi-Fi y Bluetooth (50%)
                    Column {
                        width: (parent.width - 9) / 2
                        spacing: 8

                        // Cápsula de Red / Wi-Fi
                        Rectangle {
                            width: parent.width
                            height: 57
                            radius: 22
                            color: Theme.cardBg
                            border.width: 1
                            border.color: ccWin.activeDrawer === "wifi" ? Theme.accent : Theme.borderSubtle

                            Row {
                                anchors.fill: parent
                                anchors.margins: 9
                                spacing: 8

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 36
                                    height: 36
                                    radius: 18
                                    color: Theme.wifiEnabled ? Theme.accent : Qt.rgba(1, 1, 1, 0.1)
                                    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: Theme.netDeviceType === "ethernet"
                                            ? (Theme.wifiEnabled ? "󰈀" : "󰌙")
                                            : (Theme.wifiEnabled ? "󰤨" : "󰤭")
                                        color: Theme.wifiEnabled ? "#090d16" : Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 15
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Theme.wifiEnabled = !Theme.wifiEnabled;
                                            if (Theme.hasWifi) {
                                                ccWin.runCmd(["nmcli", "radio", "wifi", Theme.wifiEnabled ? "on" : "off"]);
                                                Theme.notify("Red Wi-Fi", Theme.wifiEnabled ? "Wi-Fi activado" : "Wi-Fi apagado", "Estado inalámbrico actualizado.");
                                            } else {
                                                Theme.wifiSsid = Theme.wifiEnabled ? "Conectando..." : "Red desactivada";
                                                Theme.airplaneActive = !Theme.wifiEnabled;
                                                ccWin.runCmd(["nmcli", "networking", Theme.wifiEnabled ? "on" : "off"]);
                                                Theme.notify("Red Cableada", Theme.wifiEnabled ? "Red activada" : "Red desactivada", Theme.wifiEnabled ? "Reconectando interfaz Ethernet." : "Conectividad de red pausada.");
                                            }
                                        }
                                    }
                                }

                                // Toda el área de texto + flecha abre el drawer de red
                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 44
                                    height: 36

                                    Column {
                                        anchors.left: parent.left
                                        anchors.right: wifiChev.left
                                        anchors.rightMargin: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            width: parent.width
                                            text: Theme.wifiSsid
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: Theme.wifiEnabled ? (Theme.netDeviceType === "ethernet" ? "Ethernet" : "Conectado") : "Apagado"
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: 10
                                        }
                                    }

                                    Text {
                                        id: wifiChev
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰅀"
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        rotation: ccWin.activeDrawer === "wifi" ? 180 : 0
                                        Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ccWin.activeDrawer = (ccWin.activeDrawer === "wifi") ? "" : "wifi";
                                            if (ccWin.activeDrawer === "wifi") wifiScanProc.running = true;
                                        }
                                    }
                                }
                            }
                        }

                        // Cápsula Bluetooth
                        Rectangle {
                            width: parent.width
                            height: 57
                            radius: 22
                            color: Theme.cardBg
                            border.width: 1
                            border.color: ccWin.activeDrawer === "bt" ? Theme.accent : Theme.borderSubtle

                            Row {
                                anchors.fill: parent
                                anchors.margins: 9
                                spacing: 8

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 36
                                    height: 36
                                    radius: 18
                                    color: Theme.btEnabled ? Theme.accent : Qt.rgba(1, 1, 1, 0.1)
                                    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: Theme.btEnabled ? "󰂯" : "󰂲"
                                        color: Theme.btEnabled ? "#090d16" : Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 15
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!Theme.hasBluetooth) {
                                                Theme.btEnabled = false;
                                                Theme.btStatus = "Sin adaptador";
                                                Theme.notify("Bluetooth", "Sin adaptador Bluetooth", "No se detectó hardware Bluetooth en este equipo.");
                                                return;
                                            }
                                            Theme.btEnabled = !Theme.btEnabled;
                                            Theme.btStatus = Theme.btEnabled ? "Activo" : "Apagado";
                                            ccWin.runCmd(["bash", "-c", "timeout 3 bluetoothctl power " + (Theme.btEnabled ? "on" : "off") + " 2>/dev/null || true"]);
                                            Theme.notify("Bluetooth", Theme.btEnabled ? "Bluetooth encendido" : "Bluetooth apagado", "Controlador Bluetooth actualizado.");
                                        }
                                    }
                                }

                                // Toda el área de texto + flecha abre el drawer de Bluetooth
                                Item {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 44
                                    height: 36

                                    Column {
                                        anchors.left: parent.left
                                        anchors.right: btChev.left
                                        anchors.rightMargin: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            width: parent.width
                                            text: "Bluetooth"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            width: parent.width
                                            text: !Theme.hasBluetooth ? "Sin adaptador" : (Theme.btEnabled ? Theme.btStatus : "Apagado")
                                            color: Theme.textMuted
                                            font.family: Theme.fontSans
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        id: btChev
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰅀"
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 12
                                        rotation: ccWin.activeDrawer === "bt" ? 180 : 0
                                        Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ccWin.activeDrawer = (ccWin.activeDrawer === "bt") ? "" : "bt";
                                            if (ccWin.activeDrawer === "bt") btScanProc.running = true;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // TARJETA DE INFORMACIÓN DEL EQUIPO (CPU / RAM / GPU / TEMP)
                Rectangle {
                    width: parent.width
                    height: 82
                    radius: 22
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Row {
                            width: parent.width
                            spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰍛"
                                color: Theme.accent
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 78
                                text: Theme.cpuModel + "  ·  " + Theme.gpuModel
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Sistema ›"
                                color: Theme.accentLight
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                font.bold: true
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.ccOpen = false;
                                        ccWin.runCmd(["aphelio-doctor"]);
                                    }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 8

                            Repeater {
                                model: [
                                    { label: "CPU", val: Theme.cpuPct + "%", pct: Theme.cpuPct / 100.0, col: Theme.accent },
                                    { label: "RAM", val: Theme.ramUsed, pct: Theme.ramPct / 100.0, col: Theme.accentLight },
                                    { label: "GPU", val: Theme.gpuPct + "%", pct: Theme.gpuPct / 100.0, col: "#34d399" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: (parent.width - 16) / 3
                                    height: 36
                                    radius: 12
                                    color: Qt.rgba(1, 1, 1, 0.04)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.06)

                                    Column {
                                        anchors.fill: parent
                                        anchors.margins: 7
                                        spacing: 4
                                        Row {
                                            width: parent.width
                                            Text {
                                                text: modelData.label
                                                color: Theme.textMuted
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                            }
                                            Item { width: parent.width - 52; height: 1 }
                                            Text {
                                                text: modelData.val
                                                color: Theme.textPrimary
                                                font.family: Theme.fontMono
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }
                                        Rectangle {
                                            width: parent.width
                                            height: 3.5
                                            radius: 2
                                            color: Qt.rgba(1, 1, 1, 0.09)
                                            Rectangle {
                                                width: Math.max(4, parent.width * Math.max(0.0, Math.min(1.0, modelData.pct)))
                                                height: parent.height
                                                radius: 2
                                                color: modelData.col
                                                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // DRAWER DESPLEGABLE RED / BLUETOOTH
                Rectangle {
                    readonly property bool drawerOpen: ccWin.activeDrawer === "wifi" || ccWin.activeDrawer === "bt"
                    visible: height > 1 || drawerOpen
                    width: parent.width
                    height: drawerOpen ? 120 : 0
                    opacity: drawerOpen ? 1.0 : 0.0
                    radius: 18
                    color: Qt.rgba(0, 0, 0, 0.42)
                    border.width: 1
                    border.color: Theme.borderSubtle
                    clip: true

                    Behavior on height {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                    }

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 8
                        model: ccWin.activeDrawer === "wifi" ? wifiListModel : btListModel
                        spacing: 4
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 28
                            radius: 10
                            color: rowHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)

                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: ccWin.activeDrawer === "wifi"
                                    ? ((inUse ? "● " : "") + ssid + " (" + sig + ")")
                                    : devName
                                color: Theme.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }

                            HoverHandler { id: rowHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (ccWin.activeDrawer === "wifi") {
                                        if (action === "editor") {
                                            ccWin.runCmd(["nm-connection-editor"]);
                                        } else if (action === "wifi") {
                                            ccWin.runCmd(["nmcli", "dev", "wifi", "connect", ssid]);
                                            Theme.notify("Red Wi-Fi", "Conectando a " + ssid, "Solicitando conexión inalámbrica...");
                                        } else if (action === "conn") {
                                            ccWin.runCmd(["nmcli", "connection", inUse ? "down" : "up", ssid]);
                                            Theme.notify("Red", (inUse ? "Desconectando " : "Conectando ") + ssid, "Aplicando perfil de red...");
                                        }
                                    } else if (mac.length > 0) {
                                        ccWin.runCmd(["bash", "-c", "timeout 4 bluetoothctl connect '" + mac.replace(/'/g, "'\\''") + "' 2>/dev/null || true"]);
                                        Theme.notify("Bluetooth", "Conectando dispositivo", devName);
                                    }
                                }
                            }
                        }
                    }
                }

                // CÁPSULA APHELIO SHIELD (TOGGLE EN ESCUDO + DETALLES EN TEXTO)
                Rectangle {
                    width: parent.width
                    height: 54
                    radius: 22
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.ufwActive ? Theme.accent : Theme.borderSubtle

                    Row {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 10

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            radius: 18
                            color: Theme.ufwActive ? Theme.accent : Qt.rgba(1, 1, 1, 0.1)
                            Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰦝"
                                color: Theme.ufwActive ? "#090d16" : Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 16
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const nextState = !Theme.ufwActive;
                                    Theme.ufwActive = nextState;
                                    ufwToggleProc.command = nextState
                                        ? ["sudo", "-n", "ufw", "--force", "enable"]
                                        : ["sudo", "-n", "ufw", "disable"];
                                    ufwToggleProc.running = true;
                                }
                            }
                        }

                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 48
                            height: 36

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                Row {
                                    spacing: 6
                                    Text {
                                        text: "Aphelio Shield • UFW"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 44
                                        height: 15
                                        radius: 7
                                        color: Theme.ufwActive ? Qt.rgba(52 / 255, 211 / 255, 153 / 255, 0.25) : Qt.rgba(1, 1, 1, 0.1)
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.ufwActive ? "ACTIVO" : "OFF"
                                            color: Theme.ufwActive ? "#34d399" : Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 8
                                            font.bold: true
                                        }
                                    }
                                }
                                Text {
                                    width: parent.width
                                    text: Theme.ufwActive ? "Firewall UFW + AppArmor Activo" : "Firewall UFW Desactivado"
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ccWin.runCmd(["kitty", "-e", "bash", "-c", "sudo -n ufw status verbose; echo ''; read -p 'Presiona Enter para cerrar...'"])
                            }
                        }
                    }
                }

                // GRID 4x2 DE TOGGLES CIRCULARES (ESTRICTAMENTE SIN "Estilo" Y MODELO ESTÁTICO)
                Grid {
                    width: parent.width
                    columns: 4
                    rowSpacing: 10
                    columnSpacing: (parent.width - (4 * 72)) / 3

                    Repeater {
                        model: [
                            { id: "awake", glyph: "󰅶", label: "Despierto" },
                            { id: "night", glyph: "󰖔", label: "Luz Noche" },
                            { id: "mute",  glyph: "󰖁", label: "Silencio" },
                            { id: "plane", glyph: "󰀝", label: "Modo Avión" },
                            { id: "snip",  glyph: "󰆞", label: "Captura" },
                            { id: "rec",   glyph: "󰕧", label: "Grabar" },
                            { id: "turbo", glyph: "󱐋", label: "Turbo CPU" },
                            { id: "game",  glyph: "󰊗", label: "Modo Juego" }
                        ]

                        delegate: Column {
                            required property var modelData
                            readonly property bool isActive: ccWin.isToggleActive(modelData.id)
                            readonly property color activeCol: modelData.id === "game" ? "#34d399" : Theme.accent
                            width: 72
                            spacing: 4

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 46
                                height: 46
                                radius: 23
                                color: isActive ? activeCol : (qtHover.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06))
                                border.width: 1
                                border.color: isActive ? (modelData.id === "game" ? "#6ee7b7" : Theme.accentLight) : Theme.borderSubtle
                                scale: qtMouse.pressed ? 0.90 : (qtHover.hovered ? 1.07 : 1.0)

                                Behavior on color {
                                    ColorAnimation { duration: 200; easing.type: Easing.OutCubic }
                                }
                                Behavior on scale {
                                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }

                                // Halo exterior sutil cuando está activo
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    radius: 26
                                    color: "transparent"
                                    border.width: 2
                                    border.color: Theme.accentGlow
                                    opacity: isActive ? 1.0 : 0.0
                                    Behavior on opacity {
                                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.glyph
                                    color: isActive ? "#090d16" : Theme.textPrimary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 18
                                }

                                HoverHandler { id: qtHover }
                                MouseArea {
                                    id: qtMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ccWin.handleQuickToggle(modelData.id)
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: isActive ? activeCol : Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                font.bold: isActive
                            }
                        }
                    }
                }

                // SLIDERS SÓLIDOS SIN THUMB (BRILLO Y VOLUMEN)
                PillSlider {
                    width: parent.width
                    iconGlyph: "󰃠"
                    minValue: 15
                    maxValue: 100
                    value: Theme.brightnessPct
                    onMoved: function(nv) {
                        Theme.brightnessPct = nv;
                        if (Theme.hasBacklight) {
                            ccWin.runCmd(["brightnessctl", "-c", "backlight", "set", nv + "%"]);
                        }
                    }
                }

                PillSlider {
                    width: parent.width
                    iconGlyph: Theme.muted ? "󰖁" : "󰕾"
                    minValue: 0
                    maxValue: 100
                    value: Theme.volumePct
                    onMoved: function(nv) {
                        Theme.volumePct = nv;
                        if (nv > 0 && Theme.muted) Theme.muted = false;
                        ccWin.runCmd(["bash", "-c", "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 2>/dev/null; wpctl set-volume @DEFAULT_AUDIO_SINK@ " + nv + "% 2>/dev/null || true"]);
                    }
                }

                // SEPARADOR + NOTIFICACIONES
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.borderSubtle
                }

                Item {
                    width: parent.width
                    height: 24

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Notificaciones"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: clrTxt.implicitWidth + 16
                            height: 22
                            radius: 11
                            color: clrHov.hovered ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.1)
                            Text {
                                id: clrTxt
                                anchors.centerIn: parent
                                text: "Limpiar"
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                            }
                            HoverHandler { id: clrHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (ccWin.notifModel.count > 0 && !ccWin.clearingAllNotifs) {
                                        ccWin.clearingAllNotifs = true;
                                        clearAllTimer.restart();
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: dndTxt.implicitWidth + 16
                            height: 22
                            radius: 11
                            color: Theme.dndActive ? Theme.accent : (dndHov.hovered ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.1))
                            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Text {
                                id: dndTxt
                                anchors.centerIn: parent
                                text: "Silencio"
                                color: Theme.dndActive ? "#090d16" : Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                font.bold: Theme.dndActive
                            }
                            HoverHandler { id: dndHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Theme.dndActive = !Theme.dndActive;
                                    Theme.notify("Notificaciones", Theme.dndActive ? "Modo No Molestar activo" : "Alertas activadas", Theme.dndActive ? "Los avisos emergentes no interrumpirán tu pantalla." : "Volverás a recibir notificaciones emergentes.");
                                }
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 8

                    Text {
                        visible: ccWin.notifModel.count === 0
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: "Sin notificaciones pendientes"
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        topPadding: 10
                        bottomPadding: 10
                    }

                    Repeater {
                        model: ccWin.notifModel
                        delegate: Rectangle {
                            id: notifCard
                            required property string appName
                            required property string summary
                            required property string body
                            required property string time
                            required property int index

                            property bool dismissing: false
                            property real slideX: (dismissing || ccWin.clearingAllNotifs) ? 360 : 0

                            Behavior on slideX {
                                NumberAnimation { duration: 220; easing.type: Easing.InCubic }
                            }
                            Behavior on opacity {
                                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                            }

                            Timer {
                                id: singleDismissTimer
                                interval: 230
                                repeat: false
                                onTriggered: {
                                    if (notifCard.index >= 0 && notifCard.index < ccWin.notifModel.count) {
                                        ccWin.notifModel.remove(notifCard.index);
                                    }
                                }
                            }

                            width: parent.width
                            height: nCol.implicitHeight + 16
                            radius: 18
                            color: Theme.cardBg
                            border.width: 1
                            border.color: Theme.borderSubtle
                            opacity: (dismissing || ccWin.clearingAllNotifs) ? 0.0 : 1.0
                            transform: Translate { x: notifCard.slideX }

                            Column {
                                id: nCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 12
                                spacing: 2

                                Item {
                                    width: parent.width
                                    height: 16
                                    Text {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: appName
                                        color: Theme.accent
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    Row {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 8

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: time
                                            color: Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                        }

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 16
                                            height: 16
                                            radius: 8
                                            color: nClsHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰅖"
                                                color: nClsHov.hovered ? Theme.textPrimary : Theme.textMuted
                                                font.family: Theme.fontMono
                                                font.pixelSize: 9
                                            }
                                            HoverHandler { id: nClsHov }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (!notifCard.dismissing) {
                                                        notifCard.dismissing = true;
                                                        singleDismissTimer.restart();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                Text {
                                    width: parent.width
                                    text: summary
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: body
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                // FOOTER BATERÍA + BLOQUEAR
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.borderSubtle
                }

                Item {
                    width: parent.width
                    height: 28

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰁹  " + Theme.batteryPct + " • Aphelio OS"
                        color: "#34d399"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: lkTxt.implicitWidth + 20
                        height: 24
                        radius: 12
                        color: lkHov.hovered ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.1)
                        Text {
                            id: lkTxt
                            anchors.centerIn: parent
                            text: "Bloquear"
                            color: Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            font.bold: true
                        }
                        HoverHandler { id: lkHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Theme.closePopovers();
                                Theme.locked = true;
                            }
                        }
                    }
                }
            }
        }
    }
}

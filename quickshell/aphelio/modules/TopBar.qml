import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

PanelWindow {
    id: topBar

    anchors {
        top: Theme.barPosition !== "bottom"
        bottom: Theme.barPosition === "bottom"
        left: true
        right: true
    }

    implicitHeight: Theme.barHeight
    exclusiveZone: Theme.barAutohide ? 0 : Theme.barHeight
    exclusionMode: Theme.barAutohide ? ExclusionMode.Ignore : ExclusionMode.Normal
    color: "transparent"

    WlrLayershell.namespace: "aphelio-topbar"
    WlrLayershell.layer: WlrLayer.Top

    property string clockDate: ""
    property string clockTime: ""
    property var hoveredTaskItem: null
    property real hoveredTaskX: 0
    property int hoverSnapRev: 0

    function sanitizeWinId(s) {
        const raw = String(s || "w");
        let out = "";
        for (let i = 0; i < raw.length; i++) {
            const c = raw[i];
            const ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c === '-' || c === '_';
            out += ok ? c : "_";
        }
        return out.length > 0 ? out : "w";
    }

    Process {
        id: hoverWinshotProc
        command: ["/usr/local/bin/aphelio-winshot"]
        onExited: topBar.hoverSnapRev += 1
    }

    Timer {
        id: hoverHideTimer
        interval: 220
        repeat: false
        onTriggered: topBar.hoveredTaskItem = null
    }
    readonly property var activePlayer: (Mpris.players.values.length > 0) ? Mpris.players.values[0] : null
    readonly property bool hasMedia: activePlayer !== null && (activePlayer.isPlaying || Boolean(activePlayer.trackTitle && activePlayer.trackTitle.length > 0))
    readonly property bool barHidden: Theme.barAutohide && !barHover.hovered && !Theme.ccOpen && !Theme.hubOpen && !Theme.launcherOpen
    readonly property bool isGeoBar: Theme.barStyle === "trapezoid" || Theme.barStyle === "split" || Theme.barStyle === "notch_center" || Theme.barStyle === "ribbon" || Theme.barStyle === "arc" || Theme.barStyle === "hud"
    readonly property int targetBarWidth: Math.round(barContainer.width * Math.max(50, Math.min(100, Theme.barWidthPct)) / 100.0)
    readonly property int wingHeight: (Theme.barStyle === "notch_center" || Theme.barStyle === "arc") ? Math.round(Theme.barHeight * 0.72) : Theme.barHeight
    readonly property int pillH: Math.max(22, Math.min(32, wingHeight - 10))
    readonly property int wingVOffset: (Theme.barStyle === "notch_center" || Theme.barStyle === "arc") ? (Theme.barPosition === "bottom" ? Math.round(Theme.barHeight * 0.14) : -Math.round(Theme.barHeight * 0.14)) : 0

    HoverHandler {
        id: barHover
    }

    function updateClock() {
        const now = new Date();
        const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
        const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
        clockDate = days[now.getDay()] + " " + now.getDate() + " " + months[now.getMonth()];
        const hh = String(now.getHours()).padStart(2, "0");
        const mm = String(now.getMinutes()).padStart(2, "0");
        clockTime = hh + ":" + mm;
    }

    Component.onCompleted: updateClock()

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: topBar.updateClock()
    }

    function launchCmd(cmdArgs) {
        Quickshell.execDetached(["env", "-u", "QT_WAYLAND_DISABLE_WINDOWDECORATION"].concat(cmdArgs));
    }

    function switchWorkspace(idx) {
        Theme.activeWorkspace = idx;
        topBar.launchCmd(["bash", "-c", "if [ -n \"$HYPRLAND_INSTANCE_SIGNATURE\" ]; then hyprctl dispatch workspace " + idx + "; elif command -v wtype >/dev/null; then wtype -M logo -k " + idx + " -m logo; fi"]);
    }

    Item {
        id: barContainer
        anchors.fill: parent
        transform: Translate {
            y: topBar.barHidden ? (Theme.barPosition === "bottom" ? (Theme.barHeight - 4) : -(Theme.barHeight - 4)) : 0
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        // Fondo unificado para estilos 'drop', 'floating', 'rectangular' y 'compact'
        Rectangle {
            id: barBg
            visible: Theme.barStyle !== "pills" && Theme.barStyle !== "minimal" && !topBar.isGeoBar
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: Theme.barStyle === "compact" ? parent.verticalCenter : undefined
            anchors.top: (Theme.barStyle !== "compact" && Theme.barPosition !== "bottom") ? parent.top : undefined
            anchors.bottom: (Theme.barStyle !== "compact" && Theme.barPosition === "bottom") ? parent.bottom : undefined
            width: Theme.barStyle === "compact"
                ? Math.min(topBar.targetBarWidth - Theme.barMargin * 2, Math.max(420, leftBarRow.implicitWidth + centerPill.width + rightBarRow.implicitWidth + 76))
                : Math.max(320, topBar.targetBarWidth - (Theme.barStyle === "floating" ? Theme.barMargin * 2 : (Theme.barStyle === "drop" ? Math.max(16, Theme.barMargin * 2) : 0)))
            height: Theme.barStyle === "compact" ? Math.max(32, Theme.barHeight - 4) : (Theme.barStyle === "floating" ? Math.max(32, Theme.barHeight - 4) : Theme.barHeight)
            anchors.topMargin: Theme.barStyle === "floating" && Theme.barPosition !== "bottom" ? 4 : 0
            anchors.bottomMargin: Theme.barStyle === "floating" && Theme.barPosition === "bottom" ? 4 : 0
            color: Qt.rgba(Theme.barSurfaceColor.r, Theme.barSurfaceColor.g, Theme.barSurfaceColor.b, Theme.layoutProfile === "windows" ? 0.98 : Theme.panelOpacity)
            border.width: Theme.barStyle === "rectangular" ? 0 : 1
            border.color: Theme.borderSubtle
            radius: (Theme.barStyle === "floating" || Theme.barStyle === "compact") ? Math.min(20, Theme.barHeight / 2) : 0
            bottomLeftRadius: Theme.barStyle === "drop" && Theme.barPosition !== "bottom" ? 22 : ((Theme.barStyle === "floating" || Theme.barStyle === "compact") ? Math.min(20, Theme.barHeight / 2) : 0)
            bottomRightRadius: Theme.barStyle === "drop" && Theme.barPosition !== "bottom" ? 22 : ((Theme.barStyle === "floating" || Theme.barStyle === "compact") ? Math.min(20, Theme.barHeight / 2) : 0)
            topLeftRadius: Theme.barStyle === "drop" && Theme.barPosition === "bottom" ? 22 : ((Theme.barStyle === "floating" || Theme.barStyle === "compact") ? Math.min(20, Theme.barHeight / 2) : 0)
            topRightRadius: Theme.barStyle === "drop" && Theme.barPosition === "bottom" ? 22 : ((Theme.barStyle === "floating" || Theme.barStyle === "compact") ? Math.min(20, Theme.barHeight / 2) : 0)

            Rectangle {
                visible: Theme.barStyle === "drop" || Theme.barStyle === "rectangular"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: Theme.barPosition !== "bottom" ? parent.bottom : undefined
                anchors.top: Theme.barPosition === "bottom" ? parent.top : undefined
                height: 1.5
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
            }
        }

        // Fondos geométricos: 'trapezoid', 'split', 'notch_center', 'ribbon', 'arc', 'hud'
        Canvas {
            id: barGeoCanvas
            visible: topBar.isGeoBar
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            width: topBar.targetBarWidth
            height: parent.height
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: Theme
                function onBarStyleChanged() { barGeoCanvas.requestPaint(); }
                function onBarPositionChanged() { barGeoCanvas.requestPaint(); }
                function onBarMarginChanged() { barGeoCanvas.requestPaint(); }
                function onBarWidthPctChanged() { barGeoCanvas.requestPaint(); }
                function onAccentChanged() { barGeoCanvas.requestPaint(); }
                function onPanelBgChanged() { barGeoCanvas.requestPaint(); }
                function onBarSurfaceColorChanged() { barGeoCanvas.requestPaint(); }
            }
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (!visible || width <= 0 || height <= 0) return;
                const w = width;
                const h = height;
                const m = Math.max(4, Theme.barMargin);
                const isBot = (Theme.barPosition === "bottom");
                const yTop = isBot ? 2 : 0;
                const yBot = isBot ? h : h - 2;
                const bev = 18;
                ctx.fillStyle = Qt.rgba(Theme.barSurfaceColor.r, Theme.barSurfaceColor.g, Theme.barSurfaceColor.b, Theme.layoutProfile === "windows" ? 0.98 : Theme.panelOpacity);
                ctx.strokeStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55);
                ctx.lineWidth = 1.5;

                if (Theme.barStyle === "trapezoid") {
                    ctx.beginPath();
                    if (!isBot) {
                        ctx.moveTo(m, yTop);
                        ctx.lineTo(w - m, yTop);
                        ctx.lineTo(w - m - bev, yBot);
                        ctx.lineTo(m + bev, yBot);
                    } else {
                        ctx.moveTo(m + bev, yTop);
                        ctx.lineTo(w - m - bev, yTop);
                        ctx.lineTo(w - m, yBot);
                        ctx.lineTo(m, yBot);
                    }
                    ctx.closePath();
                    ctx.fill();
                    ctx.stroke();
                } else if (Theme.barStyle === "split") {
                    const lw = Math.max(120, leftBarRow.implicitWidth + 44);
                    const rw = Math.max(120, rightBarRow.implicitWidth + 44);
                    const cw = Math.max(120, centerPill.width + 36);
                    const cx = w / 2;
                    // Ala izquierda \____/
                    ctx.beginPath();
                    ctx.moveTo(m, 3);
                    ctx.lineTo(m + lw - bev, 3);
                    ctx.lineTo(m + lw, h - 3);
                    ctx.lineTo(m + bev, h - 3);
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();
                    // Rombo / hexágono central < ◊ >
                    ctx.beginPath();
                    ctx.moveTo(cx - cw / 2 - 12, h / 2);
                    ctx.lineTo(cx - cw / 2 + 4, 2);
                    ctx.lineTo(cx + cw / 2 - 4, 2);
                    ctx.lineTo(cx + cw / 2 + 12, h / 2);
                    ctx.lineTo(cx + cw / 2 - 4, h - 2);
                    ctx.lineTo(cx - cw / 2 + 4, h - 2);
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();
                    // Ala derecha \____/
                    ctx.beginPath();
                    ctx.moveTo(w - m - rw + bev, 3);
                    ctx.lineTo(w - m, 3);
                    ctx.lineTo(w - m - bev, h - 3);
                    ctx.lineTo(w - m - rw, h - 3);
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();
                } else if (Theme.barStyle === "notch_center") {
                    const cw = Math.max(140, centerPill.width + 44);
                    const cx = w / 2;
                    const sideH = Math.round(h * 0.72);
                    ctx.beginPath();
                    if (!isBot) {
                        ctx.moveTo(0, 0);
                        ctx.lineTo(w, 0);
                        ctx.lineTo(w, sideH);
                        ctx.lineTo(cx + cw / 2 + 14, sideH);
                        ctx.lineTo(cx + cw / 2, h - 2);
                        ctx.lineTo(cx - cw / 2, h - 2);
                        ctx.lineTo(cx - cw / 2 - 14, sideH);
                        ctx.lineTo(0, sideH);
                    } else {
                        ctx.moveTo(0, h);
                        ctx.lineTo(w, h);
                        ctx.lineTo(w, h - sideH);
                        ctx.lineTo(cx + cw / 2 + 14, h - sideH);
                        ctx.lineTo(cx + cw / 2, 2);
                        ctx.lineTo(cx - cw / 2, 2);
                        ctx.lineTo(cx - cw / 2 - 14, h - sideH);
                        ctx.lineTo(0, h - sideH);
                    }
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();
                } else if (Theme.barStyle === "ribbon") {
                    const pt = 16;
                    ctx.beginPath();
                    ctx.moveTo(m, 3);
                    ctx.lineTo(w - m, 3);
                    ctx.lineTo(w - m - pt, h / 2);
                    ctx.lineTo(w - m, h - 3);
                    ctx.lineTo(m, h - 3);
                    ctx.lineTo(m + pt, h / 2);
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();
                } else if (Theme.barStyle === "arc") {
                    const cw = Math.max(150, centerPill.width + 52);
                    const cx = w / 2;
                    const sideH = Math.round(h * 0.72);
                    ctx.beginPath();
                    if (!isBot) {
                        ctx.moveTo(0, 0); ctx.lineTo(w, 0); ctx.lineTo(w, sideH);
                        ctx.lineTo(cx + cw / 2 + 30, sideH);
                        ctx.quadraticCurveTo(cx + cw / 2 + 8, sideH, cx + cw / 2, h - 2);
                        ctx.lineTo(cx - cw / 2, h - 2);
                        ctx.quadraticCurveTo(cx - cw / 2 - 8, sideH, cx - cw / 2 - 30, sideH);
                        ctx.lineTo(0, sideH);
                    } else {
                        ctx.moveTo(0, h); ctx.lineTo(w, h); ctx.lineTo(w, h - sideH);
                        ctx.lineTo(cx + cw / 2 + 30, h - sideH);
                        ctx.quadraticCurveTo(cx + cw / 2 + 8, h - sideH, cx + cw / 2, 2);
                        ctx.lineTo(cx - cw / 2, 2);
                        ctx.quadraticCurveTo(cx - cw / 2 - 8, h - sideH, cx - cw / 2 - 30, h - sideH);
                        ctx.lineTo(0, h - sideH);
                    }
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();
                } else if (Theme.barStyle === "hud") {
                    const ch = 12;
                    ctx.beginPath();
                    ctx.moveTo(m + ch, 3);
                    ctx.lineTo(w - m - ch, 3);
                    ctx.lineTo(w - m, 3 + ch);
                    ctx.lineTo(w - m, h - 3 - ch);
                    ctx.lineTo(w - m - ch, h - 3);
                    ctx.lineTo(m + ch, h - 3);
                    ctx.lineTo(m, h - 3 - ch);
                    ctx.lineTo(m, 3 + ch);
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();
                }
            }
        }

        Item {
            id: barContentArea
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.barStyle === "compact" ? barBg.width : topBar.targetBarWidth
            height: parent.height
            clip: Theme.barStyle !== "pills" && Theme.barStyle !== "minimal"
            scale: Theme.barIconScale

            // MODO WINDOWS MINIMALISTA: Barra de tareas clásica con programas abiertos
            Item {
                id: winTaskbarArea
                visible: Theme.layoutProfile === "windows"
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 12

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    // Botón Inicio
                    Rectangle {
                        width: 34; height: 32; radius: 8
                        color: Theme.launcherOpen ? Theme.accentSoft : (wStartH.hovered ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
                        border.width: Theme.launcherOpen ? 1 : 0; border.color: Theme.accent
                        HoverHandler { id: wStartH }
                        IconImage { anchors.centerIn: parent; source: "file:///usr/share/aphelio/assets/aphelio-icon-256.png"; implicitSize: 20; mipmap: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { const n = !Theme.launcherOpen; Theme.closePopovers(); Theme.launcherOpen = n; }
                        }
                    }

                    // Vista de Tareas
                    Rectangle {
                        width: 34; height: 32; radius: 8
                        color: Theme.overviewOpen ? Theme.accentSoft : (wOvH.hovered ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
                        HoverHandler { id: wOvH }
                        Text { anchors.centerIn: parent; text: "󰕰"; color: Theme.overviewOpen ? Theme.accentLight : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 15 }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (Theme.overviewOpen) Theme.overviewOpen = false;
                                else Quickshell.execDetached(["/usr/local/bin/aphelio-shell", "--overview"]);
                            }
                        }
                    }

                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 20; color: Theme.borderSubtle }

                    // Programas abiertos en la barra tipo Windows 11 (solo icono + viñeta al pasar el puntero)
                    Repeater {
                        model: ToplevelManager.toplevels.values
                        delegate: Rectangle {
                            id: winIconTile
                            required property var modelData
                            readonly property bool act: Boolean(modelData.activated)
                            readonly property bool isSettingsTl: String(modelData.title || "").indexOf("Ajustes") !== -1
                            width: 38
                            height: 34
                            radius: 8
                            color: act ? Qt.rgba(1, 1, 1, 0.14) : (wAppH.hovered ? Qt.rgba(1, 1, 1, 0.09) : "transparent")
                            HoverHandler {
                                id: wAppH
                                onHoveredChanged: {
                                    if (hovered) {
                                        hoverHideTimer.stop();
                                        const pt = winIconTile.mapToItem(topBar.contentItem, winIconTile.width / 2, 0);
                                        topBar.hoveredTaskX = pt.x;
                                        topBar.hoveredTaskItem = {
                                            title: modelData.title || modelData.appId || "Ventana",
                                            appId: modelData.appId || "",
                                            tl: modelData,
                                            isSettings: winIconTile.isSettingsTl
                                        };
                                        if (!hoverWinshotProc.running) hoverWinshotProc.running = true;
                                    } else {
                                        hoverHideTimer.restart();
                                    }
                                }
                            }
                            IconImage {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -2
                                source: winIconTile.isSettingsTl
                                    ? Quickshell.iconPath("preferences-system", "emblem-system")
                                    : Quickshell.iconPath(modelData.appId || "", "application-x-executable")
                                implicitSize: 20
                                mipmap: true
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom; anchors.bottomMargin: 2; anchors.horizontalCenter: parent.horizontalCenter
                                width: act ? 18 : 8; height: 2.5; radius: 1.5
                                color: act ? Theme.accent : Theme.textMuted
                                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (winIconTile.isSettingsTl) {
                                        Theme.settingsOpen = !Theme.settingsOpen;
                                    } else if (modelData.activated) {
                                        modelData.minimized = true;
                                    } else {
                                        modelData.minimized = false;
                                        modelData.activate();
                                    }
                                }
                            }
                        }
                    }

                    // Ajustes si está abierto y no aparece en ToplevelManager
                    Rectangle {
                        id: wSetOnlyTile
                        visible: {
                            if (!Theme.settingsOpen) return false;
                            const list = ToplevelManager.toplevels.values;
                            for (let i = 0; i < list.length; i++) {
                                if (String(list[i].title || "").indexOf("Ajustes") !== -1) return false;
                            }
                            return true;
                        }
                        width: 38
                        height: 34
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.14)
                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered) {
                                    hoverHideTimer.stop();
                                    const pt = wSetOnlyTile.mapToItem(topBar.contentItem, wSetOnlyTile.width / 2, 0);
                                    topBar.hoveredTaskX = pt.x;
                                    topBar.hoveredTaskItem = { title: "Ajustes — Aphelio OS", appId: "preferences-system", tl: null, isSettings: true };
                                } else {
                                    hoverHideTimer.restart();
                                }
                            }
                        }
                        IconImage { anchors.centerIn: parent; anchors.verticalCenterOffset: -2; source: Quickshell.iconPath("preferences-system", "emblem-system"); implicitSize: 20; mipmap: true }
                        Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 2; anchors.horizontalCenter: parent.horizontalCenter; width: 18; height: 2.5; radius: 1.5; color: Theme.accent }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Theme.settingsOpen = !Theme.settingsOpen }
                    }
                }

                // Bandeja + Reloj/Calendario estilo Windows a la derecha
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 34
                        width: wTrayIconsRow.implicitWidth + 14
                        radius: 8
                        color: Theme.ccOpen ? Theme.accentSoft : (wTrayH.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                        HoverHandler { id: wTrayH }
                        Row {
                            id: wTrayIconsRow
                            anchors.centerIn: parent
                            spacing: 9
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Theme.wifiEnabled ? "󰤨" : "󰤭"; color: Theme.wifiEnabled ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 13 }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Theme.btEnabled ? "󰂯" : "󰂲"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 13 }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Theme.muted ? "󰖁" : "󰕾"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 13 }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Theme.batteryPct; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { const n = !Theme.ccOpen; Theme.closePopovers(); Theme.ccOpen = n; }
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 34
                        width: wClockCol.implicitWidth + 16
                        radius: 8
                        color: Theme.hubOpen ? Theme.accentSoft : (wClkH.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                        HoverHandler { id: wClkH }
                        Column {
                            id: wClockCol
                            anchors.centerIn: parent
                            spacing: 0
                            Text { anchors.right: parent.right; text: topBar.clockTime; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true }
                            Text { anchors.right: parent.right; text: topBar.clockDate; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 9 }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { const n = !Theme.hubOpen; Theme.closePopovers(); Theme.hubInitialTab = "dashboard"; Theme.hubOpen = n; }
                        }
                    }
                }
            }

            // IZQUIERDA: Marca AphelioOS + Workspaces 1..5 + Ventana Activa
            Row {
                id: leftBarRow
                visible: Theme.layoutProfile !== "windows"
                anchors.left: parent.left
                anchors.leftMargin: Theme.barStyle === "compact" ? 14 : (Theme.barMargin + (Theme.barStyle === "drop" || topBar.isGeoBar ? 20 : 0))
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: topBar.wingVOffset
                spacing: Theme.barItemBubbles ? 8 : 4
                onImplicitWidthChanged: if (topBar.isGeoBar) barGeoCanvas.requestPaint()

            GlassPill {
                visible: Theme.barShowBrand
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: brandRow.implicitWidth + (Theme.barItemBubbles ? 24 : 14)
                clickable: true
                activeGlow: Theme.launcherOpen
                onClicked: {
                    const next = !Theme.launcherOpen;
                    Theme.closePopovers();
                    Theme.launcherOpen = next;
                }

                Row {
                    id: brandRow
                    anchors.centerIn: parent
                    spacing: 8

                    IconImage {
                        anchors.verticalCenter: parent.verticalCenter
                        source: "file:///usr/share/aphelio/assets/aphelio-icon-256.png"
                        implicitSize: 20
                        mipmap: true
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            text: "Aphelio"
                            color: Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Text {
                            text: "OS"
                            color: Theme.accent
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }
                }
            }

            GlassPill {
                visible: Theme.barShowWorkspaces
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: wsRow.implicitWidth + (Theme.barItemBubbles ? 14 : 6)
                clickable: false

                Row {
                    id: wsRow
                    anchors.centerIn: parent
                    spacing: Theme.barWorkspaceStyle === "dots" ? 6 : 4

                    Repeater {
                        model: 5
                        delegate: Rectangle {
                            required property int index
                            readonly property int wsId: index + 1
                            readonly property bool isCurrent: Theme.activeWorkspace === wsId
                            readonly property var circlePalette: ["#c084fc", "#a855f7", "#7e22ce", "#38bdf8", "#34d399"]
                            readonly property var romanList: ["I", "II", "III", "IV", "V"]

                            height: Theme.barWorkspaceStyle === "dots" ? 10 : 24
                            width: {
                                if (Theme.barWorkspaceStyle === "dots") return isCurrent ? 26 : 10;
                                if (Theme.barWorkspaceStyle === "blocks") return isCurrent ? 34 : 26;
                                if (Theme.barWorkspaceStyle === "circles") return isCurrent ? 36 : 24;
                                return isCurrent ? 34 : 24;
                            }
                            radius: Theme.barWorkspaceStyle === "blocks" ? 7 : (height / 2)
                            color: {
                                if (Theme.barWorkspaceStyle === "circles") {
                                    return isCurrent ? Theme.accent : Qt.rgba(circlePalette[index].r || 0.7, circlePalette[index].g || 0.5, circlePalette[index].b || 0.9, 0.35);
                                }
                                if (Theme.barWorkspaceStyle === "dots") {
                                    return isCurrent ? Theme.accent : (wsHover.hovered ? Theme.accentLight : Qt.rgba(1, 1, 1, 0.25));
                                }
                                return isCurrent ? Theme.accent : (wsHover.hovered ? Qt.rgba(1, 1, 1, 0.14) : "transparent");
                            }
                            border.width: isCurrent && Theme.barWorkspaceStyle !== "dots" ? 1 : 0
                            border.color: isCurrent ? Theme.accentLight : "transparent"

                            Behavior on width {
                                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                            }
                            Behavior on color {
                                ColorAnimation { duration: 240; easing.type: Easing.OutCubic }
                            }

                            Text {
                                visible: Theme.barWorkspaceStyle !== "dots"
                                anchors.centerIn: parent
                                text: {
                                    if (Theme.barWorkspaceStyle === "roman") return romanList[index];
                                    if (Theme.barWorkspaceStyle === "blocks") return "E" + wsId;
                                    return wsId;
                                }
                                color: isCurrent ? "#090d16" : Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.barWorkspaceStyle === "blocks" ? 10 : 11
                                font.bold: true
                            }

                            HoverHandler { id: wsHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: topBar.switchWorkspace(wsId)
                            }
                        }
                    }
                }
            }

            GlassPill {
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: Math.min(200, winTitleRow.implicitWidth + 24)
                visible: Theme.barShowWindowTitle && barContentArea.width >= 1060 && Theme.barStyle !== "compact"

                Row {
                    id: winTitleRow
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 7
                        height: 7
                        radius: 4
                        color: Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(190, implicitWidth)
                        text: Theme.activeWindowTitle
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }

            // Vista de Tareas (Super+Tab) + Snap Layouts (Super+Z)
            GlassPill {
                visible: Theme.barShowOverview
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: Theme.barItemBubbles ? 38 : 30
                clickable: true
                activeGlow: Theme.overviewOpen
                onClicked: {
                    if (Theme.overviewOpen) {
                        Theme.overviewOpen = false;
                    } else {
                        Quickshell.execDetached(["/usr/local/bin/aphelio-shell", "--overview"]);
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: "󰕰"
                    color: Theme.overviewOpen ? Theme.accentLight : Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                }
            }

            GlassPill {
                visible: Theme.barShowSnap
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: Theme.barItemBubbles ? 38 : 30
                clickable: true
                activeGlow: Theme.snapOpen
                onClicked: {
                    const next = !Theme.snapOpen;
                    Theme.closePopovers();
                    Theme.snapOpen = next;
                }
                Text {
                    anchors.centerIn: parent
                    text: "󰖲"
                    color: Theme.snapOpen ? Theme.accentLight : Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                }
            }
        }

        // CENTRO: Hub Central (Fecha + Hora + Clima)
        GlassPill {
            id: centerPill
            visible: Theme.layoutProfile !== "windows" && Theme.barShowClock
            showBubble: Theme.barItemBubbles
            anchors.centerIn: parent
            height: Math.max(24, Math.min(34, Theme.barHeight - 10))
            width: centerRow.implicitWidth + (Theme.barItemBubbles ? 28 : 16)
            onWidthChanged: if (topBar.isGeoBar) barGeoCanvas.requestPaint()
            clickable: true
            activeGlow: Theme.hubOpen
            onClicked: {
                const next = !Theme.hubOpen;
                Theme.closePopovers();
                Theme.hubInitialTab = "dashboard";
                Theme.hubOpen = next;
            }

            Row {
                id: centerRow
                anchors.centerIn: parent
                spacing: 9

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: Theme.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: topBar.clockDate
                    color: Theme.textSecondary
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "•"
                    color: Theme.textMuted
                    font.pixelSize: 11
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: topBar.clockTime
                    color: Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.bold: true
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "|"
                    color: Theme.textMuted
                    font.pixelSize: 11
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰖐 " + Theme.tempStr
                    color: Theme.accentLight
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                }
            }
        }

        // DERECHA: Ventanas + Actualizaciones + Wayland + CPU/RAM + Bandeja Control
        Row {
            id: rightBarRow
            visible: Theme.layoutProfile !== "windows"
            anchors.right: parent.right
            anchors.rightMargin: Theme.barStyle === "compact" ? 14 : (Theme.barMargin + (Theme.barStyle === "drop" || topBar.isGeoBar ? 20 : 0))
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: topBar.wingVOffset
            spacing: Theme.barItemBubbles ? 8 : 4
            onImplicitWidthChanged: if (topBar.isGeoBar) barGeoCanvas.requestPaint()

            GlassPill {
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: Math.min(180, mediaRow.implicitWidth + (Theme.barItemBubbles ? 22 : 12))
                visible: Theme.barShowMedia && topBar.hasMedia && topBar.width >= 1060
                clickable: true
                activeGlow: topBar.activePlayer && topBar.activePlayer.isPlaying
                onClicked: {
                    Theme.closePopovers();
                    Theme.hubInitialTab = "media";
                    Theme.hubOpen = true;
                }

                Row {
                    id: mediaRow
                    anchors.centerIn: parent
                    spacing: 7

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: (topBar.activePlayer && topBar.activePlayer.isPlaying) ? "󰎈" : "󰏤"
                        color: Theme.accent
                        font.family: Theme.fontMono
                        font.pixelSize: 13
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(126, implicitWidth)
                        text: (topBar.activePlayer && topBar.activePlayer.trackTitle) ? topBar.activePlayer.trackTitle : "Media"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                }
            }

            GlassPill {
                visible: Theme.barShowWinCount
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: winCntText.implicitWidth + (Theme.barItemBubbles ? 22 : 12)
                clickable: true
                onClicked: {
                    const next = !Theme.launcherOpen;
                    Theme.closePopovers();
                    Theme.launcherOpen = next;
                }

                Text {
                    id: winCntText
                    anchors.centerIn: parent
                    text: "󰕰  " + Math.max(1, Theme.openWindows)
                    color: Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            GlassPill {
                visible: Theme.barShowUpdates
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: updText.implicitWidth + (Theme.barItemBubbles ? 24 : 12)
                clickable: true
                border.color: Theme.barItemBubbles ? (Theme.pendingUpdates === 0
                    ? (hovered ? "#34d399" : Qt.rgba(52 / 255, 211 / 255, 153 / 255, 0.35))
                    : (hovered ? "#fbbf24" : Qt.rgba(251 / 255, 191 / 255, 36 / 255, 0.35))) : "transparent"
                onClicked: topBar.launchCmd(["kitty", "-e", "bash", "-c", "sudo pacman -Syu; echo ''; read -p 'Presiona Enter para cerrar...'"])

                Text {
                    id: updText
                    anchors.centerIn: parent
                    text: Theme.pendingUpdates === 0 ? "󰄬 Al día" : ("󰇚 " + Theme.pendingUpdates + " act.")
                    color: Theme.pendingUpdates === 0 ? "#34d399" : "#fcd34d"
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            GlassPill {
                visible: Theme.barShowWayland
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: wlText.implicitWidth + (Theme.barItemBubbles ? 22 : 12)
                clickable: true
                activeGlow: Theme.settingsOpen
                onClicked: {
                    const next = !Theme.settingsOpen;
                    Theme.closePopovers();
                    Theme.settingsOpen = next;
                }

                Text {
                    id: wlText
                    anchors.centerIn: parent
                    text: "󰌽 Wayland"
                    color: Theme.accent
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            GlassPill {
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: monText.implicitWidth + (Theme.barItemBubbles ? 24 : 12)
                visible: Theme.barShowSystem && topBar.width >= 1120
                clickable: true
                onClicked: {
                    Theme.closePopovers();
                    Theme.hubInitialTab = "performance";
                    Theme.hubOpen = true;
                }

                Text {
                    id: monText
                    anchors.centerIn: parent
                    text: "CPU " + Theme.cpuPct + "%  |  RAM " + Theme.ramUsed
                    color: Theme.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            GlassPill {
                visible: Theme.barShowTray
                showBubble: Theme.barItemBubbles
                height: topBar.pillH
                width: trayRow.implicitWidth + (Theme.barItemBubbles ? 24 : 12)
                clickable: true
                activeGlow: Theme.ccOpen
                onClicked: {
                    const next = !Theme.ccOpen;
                    Theme.closePopovers();
                    Theme.ccOpen = next;
                }

                Row {
                    id: trayRow
                    anchors.centerIn: parent
                    spacing: 9

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.netDeviceType === "ethernet"
                            ? (Theme.wifiEnabled ? "󰈀" : "󰌙")
                            : (Theme.wifiEnabled ? "󰤨" : "󰤭")
                        color: Theme.wifiEnabled ? Theme.accent : Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.btEnabled ? "󰂯" : "󰂲"
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.muted ? "󰖁" : (Theme.volumePct + "%")
                        color: Theme.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.batteryPct
                        color: "#34d399"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                    }
                }
            }
        }
        }
    }

    // Viñeta de vista previa estilo Windows 11 al pasar el puntero sobre un icono
    PanelWindow {
        id: winPreviewPopup
        visible: Theme.layoutProfile === "windows" && topBar.hoveredTaskItem !== null
        anchors {
            bottom: true
            left: true
        }
        margins {
            bottom: Theme.barHeight + 8
            left: Math.max(8, Math.round(topBar.hoveredTaskX - 116))
        }
        implicitWidth: 232
        implicitHeight: 162
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "aphelio-taskbar-preview"

        Rectangle {
            anchors.fill: parent
            radius: 14
            color: Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.03), Math.min(1, Theme.surfaceBase.g + 0.03), Math.min(1, Theme.surfaceBase.b + 0.04), 0.98)
            border.width: 1
            border.color: Theme.accent

            HoverHandler {
                onHoveredChanged: {
                    if (hovered) hoverHideTimer.stop();
                    else hoverHideTimer.restart();
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const it = topBar.hoveredTaskItem;
                    topBar.hoveredTaskItem = null;
                    if (!it) return;
                    if (it.isSettings) Theme.settingsOpen = true;
                    else if (it.tl) { it.tl.minimized = false; it.tl.activate(); }
                }
            }

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                Row {
                    width: parent.width
                    spacing: 7
                    IconImage {
                        anchors.verticalCenter: parent.verticalCenter
                        source: (topBar.hoveredTaskItem && topBar.hoveredTaskItem.isSettings)
                            ? Quickshell.iconPath("preferences-system", "emblem-system")
                            : Quickshell.iconPath(topBar.hoveredTaskItem ? topBar.hoveredTaskItem.appId : "", "application-x-executable")
                        implicitSize: 16
                        mipmap: true
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 46
                        text: topBar.hoveredTaskItem ? topBar.hoveredTaskItem.title : ""
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20; height: 20; radius: 6
                        color: pClsH.hovered ? "#f43f5e" : Qt.rgba(1, 1, 1, 0.08)
                        HoverHandler { id: pClsH }
                        Text { anchors.centerIn: parent; text: "✕"; color: "#ffffff"; font.pixelSize: 9; font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const it = topBar.hoveredTaskItem;
                                topBar.hoveredTaskItem = null;
                                if (!it) return;
                                if (it.isSettings) Theme.settingsOpen = false;
                                else if (it.tl) it.tl.close();
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: parent.height - 28
                    radius: 10
                    color: "#090b10"
                    border.width: 1
                    border.color: Theme.borderSubtle
                    clip: true

                    Image {
                        id: pvWinImg
                        anchors.fill: parent
                        visible: status === Image.Ready
                        source: (winPreviewPopup.visible && topBar.hoveredTaskItem && topBar.hoverSnapRev >= 0)
                            ? ("file:///tmp/aphelio-win-" + topBar.sanitizeWinId(topBar.hoveredTaskItem.appId) + ".ppm")
                            : ""
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        cache: false
                    }

                    IconImage {
                        visible: !pvWinImg.visible
                        anchors.centerIn: parent
                        source: (topBar.hoveredTaskItem && topBar.hoveredTaskItem.isSettings)
                            ? Quickshell.iconPath("preferences-system", "emblem-system")
                            : Quickshell.iconPath(topBar.hoveredTaskItem ? topBar.hoveredTaskItem.appId : "", "application-x-executable")
                        implicitSize: 42
                        mipmap: true
                    }
                }
            }
        }
    }
}

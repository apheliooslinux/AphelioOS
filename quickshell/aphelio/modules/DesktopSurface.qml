import QtQuick
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import ".."

Scope {
    id: desktopScope

    // 1. Capa de escritorio nativa (Bottom): Wallpaper animado + gestión limpia de clics
    PanelWindow {
        id: desktopWin

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "aphelio-desktop-surface"

        property bool useA: true
        property string srcA: ""
        property string srcB: ""
        property int wpAnimMode: 0
        property real wpProgress: 1.0
        readonly property bool isVideo: Theme.isVideoFile(Theme.currentWallpaper)
        readonly property real minWidgetY: (Theme.barPosition !== "bottom") ? (Theme.barHeight + 8) : 12
        readonly property real minWidgetBottomPad: (Theme.barPosition === "bottom") ? (Theme.barHeight + 8) : 12

        NumberAnimation {
            id: wpTransAnim
            target: desktopWin
            property: "wpProgress"
            from: 0.0
            to: 1.0
            duration: 860
            easing.type: Easing.OutExpo
        }

        function updateWallpaper(wp) {
            if (!wp || wp.toLowerCase().endsWith(".mp4")) return;
            const uri = "file://" + wp;
            if (useA && srcA === uri) return;
            if (!useA && srcB === uri) return;
            const hadPrev = (srcA !== "" || srcB !== "");
            if (useA) {
                srcB = uri;
                useA = false;
            } else {
                srcA = uri;
                useA = true;
            }
            if (hadPrev) {
                wpAnimMode = (wpAnimMode + 1) % 5;
                wpProgress = 0.0;
                wpTransAnim.restart();
            } else {
                wpProgress = 1.0;
            }
        }

        Component.onCompleted: {
            if (Theme.settingsLoaded && !isVideo && Theme.currentWallpaper) {
                srcA = "file://" + Theme.currentWallpaper;
                useA = true;
            }
        }

        Connections {
            target: Theme
            function onSettingsLoadedChanged() {
                if (Theme.settingsLoaded && !desktopWin.isVideo && Theme.currentWallpaper && desktopWin.srcA === "" && desktopWin.srcB === "") {
                    desktopWin.srcA = "file://" + Theme.currentWallpaper;
                    desktopWin.useA = true;
                }
            }
            function onCurrentWallpaperChanged() {
                if (Theme.settingsLoaded) desktopWin.updateWallpaper(Theme.currentWallpaper);
            }
        }

        // Fondo oscuro tras el escritorio cuando está en modo Zoom-Out de Edición
        Rectangle {
            anchors.fill: parent
            color: "#03050a"
            opacity: Theme.widgetEditMode ? 0.92 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }

        function snap20(v) {
            const nearest = Math.round(v / 40) * 40;
            return Math.abs(v - nearest) <= 12 ? nearest : Math.round(v);
        }

        function persistWidgetPos(tgt) {
            if (!tgt) return;
            const nx = Math.round(tgt.x);
            const ny = Math.round(tgt.y);
            if (tgt === wClock) { Theme.widgetClockX = nx; Theme.widgetClockY = ny; }
            else if (tgt === wTelemetry) { Theme.widgetTelemetryX = nx; Theme.widgetTelemetryY = ny; }
            else if (tgt === wWeather) { Theme.widgetWeatherX = nx; Theme.widgetWeatherY = ny; }
            else if (tgt === wDate) { Theme.widgetDateX = nx; Theme.widgetDateY = ny; }
            else if (tgt === wMedia) { Theme.widgetMediaX = nx; Theme.widgetMediaY = ny; }
            else if (tgt === wCalendar) { Theme.widgetCalendarX = nx; Theme.widgetCalendarY = ny; }
            else if (tgt === wNetwork) { Theme.widgetNetworkX = nx; Theme.widgetNetworkY = ny; }
            else if (tgt === wAudio) { Theme.widgetAudioX = nx; Theme.widgetAudioY = ny; }
            else if (tgt === wNotes) { Theme.widgetNotesX = nx; Theme.widgetNotesY = ny; }
            else if (tgt === wGpu) { Theme.widgetGpuX = nx; Theme.widgetGpuY = ny; }
            else if (tgt === wShortcuts) { Theme.widgetShortcutsX = nx; Theme.widgetShortcutsY = ny; }
            else if (tgt === wGame) { Theme.widgetGameX = nx; Theme.widgetGameY = ny; }
            else if (tgt === wPomodoro) { Theme.widgetPomodoroX = nx; Theme.widgetPomodoroY = ny; }
            else if (tgt === wGallery) { Theme.widgetGalleryX = nx; Theme.widgetGalleryY = ny; }
            else if (tgt === wVisualizer) { Theme.widgetVisualizerX = nx; Theme.widgetVisualizerY = ny; }
            else if (tgt === wOrb) { Theme.widgetOrbX = nx; Theme.widgetOrbY = ny; }
            else if (tgt === wCompass) { Theme.widgetCompassX = nx; Theme.widgetCompassY = ny; }
            else if (tgt === wQuote) { Theme.widgetQuoteX = nx; Theme.widgetQuoteY = ny; }
            else if (tgt === wTodo) { Theme.widgetTodoX = nx; Theme.widgetTodoY = ny; }
            else if (tgt === wTimeProg) { Theme.widgetTimeProgX = nx; Theme.widgetTimeProgY = ny; }
            else if (tgt === wGauge) { Theme.widgetGaugeX = nx; Theme.widgetGaugeY = ny; }
            else if (tgt === wWeatherPill) { Theme.widgetWeatherPillX = nx; Theme.widgetWeatherPillY = ny; }
            else if (tgt === wCircleVis) { Theme.widgetCircleVisX = nx; Theme.widgetCircleVisY = ny; }
            else if (tgt === wAphelioDisc) { Theme.widgetAphelioDiscX = nx; Theme.widgetAphelioDiscY = ny; }
        }

        Connections {
            target: Theme
            function onWidgetDroppedFromDock(wid, sx, sy) {
                const lx = Math.max(8, Math.min(widgetsLayer.width - 160, desktopWin.snap20((sx - desktopStage.x) / desktopStage.scale - 24)));
                const ly = Math.max(desktopWin.minWidgetY, Math.min(widgetsLayer.height - 140 - desktopWin.minWidgetBottomPad, desktopWin.snap20((sy - desktopStage.y) / desktopStage.scale - 60)));
                if (wid === "clock") { Theme.widgetClockX = lx; Theme.widgetClockY = ly; Theme.widgetClockPinned = true; }
                else if (wid === "telemetry") { Theme.widgetTelemetryX = lx; Theme.widgetTelemetryY = ly; Theme.widgetTelemetryPinned = true; }
                else if (wid === "weather") { Theme.widgetWeatherX = lx; Theme.widgetWeatherY = ly; Theme.widgetWeatherPinned = true; }
                else if (wid === "date") { Theme.widgetDateX = lx; Theme.widgetDateY = ly; Theme.widgetDatePinned = true; }
                else if (wid === "media") { Theme.widgetMediaX = lx; Theme.widgetMediaY = ly; Theme.widgetMediaPinned = true; }
                else if (wid === "calendar") { Theme.widgetCalendarX = lx; Theme.widgetCalendarY = ly; Theme.widgetCalendarPinned = true; }
                else if (wid === "network") { Theme.widgetNetworkX = lx; Theme.widgetNetworkY = ly; Theme.widgetNetworkPinned = true; }
                else if (wid === "audio") { Theme.widgetAudioX = lx; Theme.widgetAudioY = ly; Theme.widgetAudioPinned = true; }
                else if (wid === "notes") { Theme.widgetNotesX = lx; Theme.widgetNotesY = ly; Theme.widgetNotesPinned = true; }
                else if (wid === "gpu") { Theme.widgetGpuX = lx; Theme.widgetGpuY = ly; Theme.widgetGpuPinned = true; }
                else if (wid === "shortcuts") { Theme.widgetShortcutsX = lx; Theme.widgetShortcutsY = ly; Theme.widgetShortcutsPinned = true; }
                else if (wid === "game") { Theme.widgetGameX = lx; Theme.widgetGameY = ly; Theme.widgetGamePinned = true; }
                else if (wid === "pomodoro") { Theme.widgetPomodoroX = lx; Theme.widgetPomodoroY = ly; Theme.widgetPomodoroPinned = true; }
                else if (wid === "gallery") { Theme.widgetGalleryX = lx; Theme.widgetGalleryY = ly; Theme.widgetGalleryPinned = true; }
                else if (wid === "visualizer") { Theme.widgetVisualizerX = lx; Theme.widgetVisualizerY = ly; Theme.widgetVisualizerPinned = true; }
                else if (wid === "orb") { Theme.widgetOrbX = lx; Theme.widgetOrbY = ly; Theme.widgetOrbPinned = true; }
                else if (wid === "compass") { Theme.widgetCompassX = lx; Theme.widgetCompassY = ly; Theme.widgetCompassPinned = true; }
                else if (wid === "quote") { Theme.widgetQuoteX = lx; Theme.widgetQuoteY = ly; Theme.widgetQuotePinned = true; }
                else if (wid === "todo") { Theme.widgetTodoX = lx; Theme.widgetTodoY = ly; Theme.widgetTodoPinned = true; }
                else if (wid === "timeprog") { Theme.widgetTimeProgX = lx; Theme.widgetTimeProgY = ly; Theme.widgetTimeProgPinned = true; }
                else if (wid === "gauge") { Theme.widgetGaugeX = lx; Theme.widgetGaugeY = ly; Theme.widgetGaugePinned = true; }
                else if (wid === "weatherpill") { Theme.widgetWeatherPillX = lx; Theme.widgetWeatherPillY = ly; Theme.widgetWeatherPillPinned = true; }
                else if (wid === "circlevis") { Theme.widgetCircleVisX = lx; Theme.widgetCircleVisY = ly; Theme.widgetCircleVisPinned = true; }
                else if (wid === "apheliodisc") { Theme.widgetAphelioDiscX = lx; Theme.widgetAphelioDiscY = ly; Theme.widgetAphelioDiscPinned = true; }
                Theme.settingsChanged();
            }
        }

        // ESCENARIO DE ESCRITORIO: hace zoom-out y se desplaza a la derecha en Modo Edición
        Rectangle {
            id: desktopStage
            width: desktopWin.width
            height: desktopWin.height
            transformOrigin: Item.TopLeft
            readonly property real editScale: Math.min(0.64, Math.max(0.50, (desktopWin.width - 392) / Math.max(1, desktopWin.width)))
            scale: Theme.widgetEditMode ? editScale : 1.0
            x: Theme.widgetEditMode ? (368 + Math.max(12, ((desktopWin.width - 368) - width * editScale) / 2)) : 0
            y: Theme.widgetEditMode ? (112 + Math.max(8, ((desktopWin.height - 130) - height * editScale) / 2)) : 0
            radius: Theme.widgetEditMode ? 24 : 0
            color: (Theme.widgetEditMode || desktopWin.srcA !== "" || desktopWin.srcB !== "") ? "#05070d" : "transparent"
            border.width: Theme.widgetEditMode ? 2 : 0
            border.color: Theme.accent
            clip: true

            Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

            // Reproductor nativo GPU (QtMultimedia) para fondos en video .mp4/.webm/.mkv con auto-pausa inteligente
            MediaPlayer {
                id: wallVideoPlayer
                source: desktopWin.isVideo ? ("file://" + Theme.currentWallpaper) : ""
                loops: MediaPlayer.Infinite
                videoOutput: wallVideoOut
                readonly property bool shouldPlay: desktopWin.isVideo
                    && !Theme.locked
                    && !(Theme.openWindows > 0 && ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen)
                onShouldPlayChanged: {
                    if (shouldPlay) play();
                    else pause();
                }
                onSourceChanged: {
                    if (source !== "" && shouldPlay) play();
                    else stop();
                }
            }

            VideoOutput {
                id: wallVideoOut
                z: 2
                anchors.fill: parent
                visible: desktopWin.isVideo
                fillMode: VideoOutput.PreserveAspectCrop
            }

            // Capa A con 5 transiciones cinemáticas alternadas
            Rectangle {
                id: wrapA
                readonly property bool isIncoming: desktopWin.useA
                readonly property real p: desktopWin.wpProgress
                z: isIncoming ? 2 : 1
                color: "transparent"
                clip: true
                visible: !desktopWin.isVideo && opacity > 0.005
                anchors.centerIn: (desktopWin.wpAnimMode === 0 && isIncoming) ? parent : undefined
                x: (desktopWin.wpAnimMode === 0 && isIncoming) ? (parent.width - width) / 2
                    : (desktopWin.wpAnimMode === 2 ? 0 : (desktopWin.wpAnimMode === 1 ? 0 : 0))
                y: (desktopWin.wpAnimMode === 0 && isIncoming) ? (parent.height - height) / 2
                    : (desktopWin.wpAnimMode === 2
                        ? (isIncoming ? (1.0 - p) * parent.height * 0.20 : -p * parent.height * 0.08)
                        : 0)
                width: (desktopWin.wpAnimMode === 0 && isIncoming)
                    ? parent.width * (0.14 + 0.86 * p)
                    : ((desktopWin.wpAnimMode === 1 && isIncoming) ? parent.width * p : parent.width)
                height: (desktopWin.wpAnimMode === 0 && isIncoming)
                    ? parent.height * (0.14 + 0.86 * p)
                    : parent.height
                radius: (desktopWin.wpAnimMode === 0 && isIncoming) ? Math.max(0, width * 0.5 * (1.0 - p)) : 0
                opacity: (desktopWin.wpAnimMode === 0 || desktopWin.wpAnimMode === 1)
                    ? (isIncoming ? Math.min(1.0, p * 2.2) : (1.0 - p * 0.45))
                    : (isIncoming ? p : (1.0 - p * 0.72))

                Image {
                    id: imgA
                    width: desktopStage.width
                    height: desktopStage.height
                    x: (desktopWin.wpAnimMode === 0 && wrapA.isIncoming) ? -(desktopStage.width - wrapA.width) / 2 : 0
                    y: (desktopWin.wpAnimMode === 0 && wrapA.isIncoming) ? -(desktopStage.height - wrapA.height) / 2 : 0
                    source: desktopWin.srcA
                    sourceSize: Qt.size(Math.max(1, desktopWin.width), Math.max(1, desktopWin.height))
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    rotation: desktopWin.wpAnimMode === 3
                        ? (wrapA.isIncoming ? -1.6 * (1.0 - wrapA.p) : 1.2 * wrapA.p)
                        : 0
                    scale: {
                        if (desktopWin.wpAnimMode === 0) return wrapA.isIncoming ? (1.06 - 0.06 * wrapA.p) : (1.0 - 0.03 * wrapA.p);
                        if (desktopWin.wpAnimMode === 1) return wrapA.isIncoming ? (1.04 - 0.04 * wrapA.p) : (1.0 - 0.02 * wrapA.p);
                        if (desktopWin.wpAnimMode === 2) return wrapA.isIncoming ? (1.06 - 0.06 * wrapA.p) : (1.0 - 0.04 * wrapA.p);
                        if (desktopWin.wpAnimMode === 3) return wrapA.isIncoming ? (1.14 - 0.14 * wrapA.p) : (1.0 + 0.05 * wrapA.p);
                        return wrapA.isIncoming ? (1.05 - 0.05 * wrapA.p) : 1.0;
                    }
                }
            }

            // Capa B con 5 transiciones cinemáticas alternadas
            Rectangle {
                id: wrapB
                readonly property bool isIncoming: !desktopWin.useA
                readonly property real p: desktopWin.wpProgress
                z: isIncoming ? 2 : 1
                color: "transparent"
                clip: true
                visible: !desktopWin.isVideo && opacity > 0.005
                anchors.centerIn: (desktopWin.wpAnimMode === 0 && isIncoming) ? parent : undefined
                x: (desktopWin.wpAnimMode === 0 && isIncoming) ? (parent.width - width) / 2 : 0
                y: (desktopWin.wpAnimMode === 0 && isIncoming) ? (parent.height - height) / 2
                    : (desktopWin.wpAnimMode === 2
                        ? (isIncoming ? (1.0 - p) * parent.height * 0.20 : -p * parent.height * 0.08)
                        : 0)
                width: (desktopWin.wpAnimMode === 0 && isIncoming)
                    ? parent.width * (0.14 + 0.86 * p)
                    : ((desktopWin.wpAnimMode === 1 && isIncoming) ? parent.width * p : parent.width)
                height: (desktopWin.wpAnimMode === 0 && isIncoming)
                    ? parent.height * (0.14 + 0.86 * p)
                    : parent.height
                radius: (desktopWin.wpAnimMode === 0 && isIncoming) ? Math.max(0, width * 0.5 * (1.0 - p)) : 0
                opacity: (desktopWin.wpAnimMode === 0 || desktopWin.wpAnimMode === 1)
                    ? (isIncoming ? Math.min(1.0, p * 2.2) : (1.0 - p * 0.45))
                    : (isIncoming ? p : (1.0 - p * 0.72))

                Image {
                    id: imgB
                    width: desktopStage.width
                    height: desktopStage.height
                    x: (desktopWin.wpAnimMode === 0 && wrapB.isIncoming) ? -(desktopStage.width - wrapB.width) / 2 : 0
                    y: (desktopWin.wpAnimMode === 0 && wrapB.isIncoming) ? -(desktopStage.height - wrapB.height) / 2 : 0
                    source: desktopWin.srcB
                    sourceSize: Qt.size(Math.max(1, desktopWin.width), Math.max(1, desktopWin.height))
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    rotation: desktopWin.wpAnimMode === 3
                        ? (wrapB.isIncoming ? -1.6 * (1.0 - wrapB.p) : 1.2 * wrapB.p)
                        : 0
                    scale: {
                        if (desktopWin.wpAnimMode === 0) return wrapB.isIncoming ? (1.06 - 0.06 * wrapB.p) : (1.0 - 0.03 * wrapB.p);
                        if (desktopWin.wpAnimMode === 1) return wrapB.isIncoming ? (1.04 - 0.04 * wrapB.p) : (1.0 - 0.02 * wrapB.p);
                        if (desktopWin.wpAnimMode === 2) return wrapB.isIncoming ? (1.06 - 0.06 * wrapB.p) : (1.0 - 0.04 * wrapB.p);
                        if (desktopWin.wpAnimMode === 3) return wrapB.isIncoming ? (1.14 - 0.14 * wrapB.p) : (1.0 + 0.05 * wrapB.p);
                        return wrapB.isIncoming ? (1.05 - 0.05 * wrapB.p) : 1.0;
                    }
                }
            }

            // Haz de luz en barrido lateral (Modo 1) o aurora diagonal (Modo 4)
            Rectangle {
                z: 3
                width: desktopWin.wpAnimMode === 1 ? 6 : parent.width * 0.55
                height: parent.height
                visible: desktopWin.wpProgress < 0.99 && (desktopWin.wpAnimMode === 1 || desktopWin.wpAnimMode === 4)
                x: desktopWin.wpAnimMode === 1
                    ? (parent.width * desktopWin.wpProgress - 3)
                    : (-width + (parent.width + width * 2) * desktopWin.wpProgress)
                opacity: Math.sin(desktopWin.wpProgress * Math.PI) * (desktopWin.wpAnimMode === 1 ? 0.65 : 0.24)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Theme.accentLight }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // CUADRÍCULA DE ALINEACIÓN VISIBLE EN MODO EDICIÓN
            Canvas {
                id: snapGridCanvas
                z: 10
                anchors.fill: parent
                visible: Theme.widgetEditMode
                opacity: 0.72
                onVisibleChanged: if (visible) requestPaint()
                onWidthChanged: if (visible) requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.strokeStyle = "rgba(15, 23, 42, 0.28)";
                    ctx.lineWidth = 1;
                    const step = 40;
                    for (let gx = 24; gx < width - 24; gx += step) {
                        ctx.beginPath(); ctx.moveTo(gx, 60); ctx.lineTo(gx, height - 64); ctx.stroke();
                    }
                    for (let gy = 60; gy < height - 64; gy += step) {
                        ctx.beginPath(); ctx.moveTo(24, gy); ctx.lineTo(width - 24, gy); ctx.stroke();
                    }
                    ctx.fillStyle = Theme.accent;
                    for (let gx = 24; gx < width - 24; gx += step) {
                        for (let gy = 60; gy < height - 64; gy += step) {
                            ctx.beginPath();
                            ctx.arc(gx, gy, 1.8, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }

            // Clic izquierdo solo cierra popovers; clic derecho abre el menú contextual Quickshell
            MouseArea {
                z: 15
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: function(mouse) {
                    if (mouse.button === Qt.LeftButton) {
                        Theme.closePopovers();
                    } else if (mouse.button === Qt.RightButton) {
                        Theme.closePopovers();
                        Theme.ctxMenuX = mouse.x;
                        Theme.ctxMenuY = mouse.y;
                        Theme.ctxMenuOpen = true;
                    }
                }
            }

            // WIDGETS FLOTANTES Y ARRASTRABLES EN ESCRITORIO
            Item {
                id: widgetsLayer
                z: 20
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.topMargin: 0
                anchors.bottomMargin: 6

            component WidgetEditChrome: Item {
                id: chromeRoot
                anchors.fill: parent
                visible: Theme.widgetEditMode
                z: 30
                signal unpinRequested()
                signal resized(real newScale)
                property real currentScale: 1.0

                // Arrastre magnético en vivo sobre la cuadrícula en Modo Edición
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real startMouseX: 0
                    property real startMouseY: 0
                    property real startItemX: 0
                    property real startItemY: 0
                    onPressed: function(m) {
                        const tgt = chromeRoot.parent;
                        const pt = mapToItem(widgetsLayer, m.x, m.y);
                        startMouseX = pt.x;
                        startMouseY = pt.y;
                        startItemX = tgt.x;
                        startItemY = tgt.y;
                    }
                    onPositionChanged: function(m) {
                        if (!pressed) return;
                        const tgt = chromeRoot.parent;
                        const pt = mapToItem(widgetsLayer, m.x, m.y);
                        const rawX = Math.max(0, Math.min(widgetsLayer.width - tgt.width, startItemX + (pt.x - startMouseX)));
                        const rawY = Math.max(desktopWin.minWidgetY, Math.min(widgetsLayer.height - tgt.height, startItemY + (pt.y - startMouseY)));
                        const nearX = Math.round(rawX / 40) * 40;
                        const nearY = Math.round(rawY / 40) * 40;
                        tgt.x = Math.abs(rawX - nearX) <= 12 ? nearX : Math.round(rawX);
                        tgt.y = Math.max(desktopWin.minWidgetY, Math.abs(rawY - nearY) <= 12 ? nearY : Math.round(rawY));
                    }
                    onReleased: {
                        desktopWin.persistWidgetPos(chromeRoot.parent);
                        Theme.settingsChanged();
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    radius: 28
                    color: "transparent"
                    border.width: 1.5
                    border.color: Theme.accent
                }

                // Cápsula superior izquierda: ajustar tamaño (− / % / +)
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: -10
                    anchors.leftMargin: -4
                    width: sizePillRow.implicitWidth + 10
                    height: 22
                    radius: 11
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.94)
                    border.width: 1
                    border.color: Theme.accent

                    Row {
                        id: sizePillRow
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            width: 18; height: 18; radius: 9
                            color: decHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
                            Text { anchors.centerIn: parent; text: "−"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                            HoverHandler { id: decHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const ns = Math.max(0.65, Math.min(1.85, Math.round((chromeRoot.currentScale - 0.10) * 100) / 100));
                                    chromeRoot.resized(ns);
                                    Theme.settingsChanged();
                                }
                            }
                        }

                        Rectangle {
                            width: pctTxt.implicitWidth + 6; height: 18; radius: 9
                            color: pctHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                            Text {
                                id: pctTxt
                                anchors.centerIn: parent
                                text: Math.round(chromeRoot.currentScale * 100) + "%"
                                color: Theme.accentLight
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                            }
                            HoverHandler { id: pctHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const presets = [0.80, 1.00, 1.25, 1.50];
                                    let next = 0.80;
                                    for (let i = 0; i < presets.length; i++) {
                                        if (chromeRoot.currentScale < presets[i] - 0.03) { next = presets[i]; break; }
                                    }
                                    chromeRoot.resized(next);
                                    Theme.settingsChanged();
                                }
                            }
                        }

                        Rectangle {
                            width: 18; height: 18; radius: 9
                            color: incHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
                            Text { anchors.centerIn: parent; text: "+"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                            HoverHandler { id: incHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const ns = Math.max(0.65, Math.min(1.85, Math.round((chromeRoot.currentScale + 0.10) * 100) / 100));
                                    chromeRoot.resized(ns);
                                    Theme.settingsChanged();
                                }
                            }
                        }
                    }
                }

                // Botón quitar (×)
                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: -6
                    width: 22; height: 22; radius: 11
                    color: "#f43f5e"
                    Text { anchors.centerIn: parent; text: "×"; color: "#ffffff"; font.pixelSize: 14; font.bold: true }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: chromeRoot.unpinRequested()
                    }
                }

                // Tirador para escalar libremente en 2D (↘)
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: -6
                    width: 24; height: 24; radius: 12
                    color: Theme.accent
                    Text { anchors.centerIn: parent; text: "↘"; color: "#090d16"; font.pixelSize: 13; font.bold: true }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeFDiagCursor
                        property real startX: 0
                        property real startY: 0
                        property real startScale: 1.0
                        onPressed: function(m) {
                            const pt = mapToItem(widgetsLayer, m.x, m.y);
                            startX = pt.x;
                            startY = pt.y;
                            startScale = chromeRoot.currentScale;
                        }
                        onPositionChanged: function(m) {
                            if (!pressed) return;
                            const pt = mapToItem(widgetsLayer, m.x, m.y);
                            const delta = ((pt.x - startX) + (pt.y - startY)) / 220.0;
                            const ns = Math.max(0.65, Math.min(1.85, startScale + delta));
                            chromeRoot.resized(ns);
                        }
                        onReleased: {
                        desktopWin.persistWidgetPos(chromeRoot.parent);
                        Theme.settingsChanged();
                    }
                    }
                }
            }

            property string dHour: "00"
            property string dMin: "00"
            property string dSec: "00"
            property string dDate: ""
            readonly property var mprisPlayer: (Mpris.players.values.length > 0) ? Mpris.players.values[0] : null

            function updateDesktopClock() {
                const n = new Date();
                dHour = String(n.getHours()).padStart(2, "0");
                dMin = String(n.getMinutes()).padStart(2, "0");
                dSec = String(n.getSeconds()).padStart(2, "0");
                const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
                const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
                dDate = days[n.getDay()] + ", " + n.getDate() + " " + months[n.getMonth()];
            }

            Component.onCompleted: updateDesktopClock()
            Timer {
                interval: 1000
                running: Theme.widgetClockPinned
                repeat: true
                onTriggered: widgetsLayer.updateDesktopClock()
            }

            // 1. Reloj Multiforma (Flor Scalloped / Analógico Orbital / Tipográfico Sin Caja)
            Item {
                id: wClock
                scale: Theme.widgetClockScale
                visible: Theme.desktopClockEnabled && Theme.widgetClockPinned
                width: 156
                height: 156
                x: Theme.widgetClockX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetClockX) : (widgetsLayer.width - width - 16)
                y: Theme.widgetClockY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetClockY) : 20

                HoverHandler { id: clkHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode
                    cursorShape: Qt.SizeAllCursor
                    drag.target: wClock
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wClock.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wClock.height)
                    onReleased: { Theme.widgetClockX = desktopWin.snap20(wClock.x); Theme.widgetClockY = desktopWin.snap20(wClock.y); Theme.settingsChanged(); }
                }

                // Estilo 0: Flor Scalloped M3
                Canvas {
                    visible: Theme.widgetClockStyle === 0
                    anchors.fill: parent
                    property color bgCol: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.84)
                    property color brCol: clkHov.hovered ? Theme.accent : Theme.borderSubtle
                    onBgColChanged: requestPaint()
                    onBrColChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const cx = width / 2, cy = height / 2;
                        const lobes = 10, rBase = 60, amp = 8;
                        ctx.beginPath();
                        for (let i = 0; i <= 180; i++) {
                            const a = (i / 180) * Math.PI * 2;
                            const r = rBase + amp * Math.cos(lobes * a);
                            const px = cx + r * Math.cos(a);
                            const py = cy + r * Math.sin(a);
                            if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
                        }
                        ctx.closePath();
                        ctx.fillStyle = bgCol;
                        ctx.fill();
                        ctx.lineWidth = clkHov.hovered ? 2 : 1.2;
                        ctx.strokeStyle = brCol;
                        ctx.stroke();
                    }
                }

                Column {
                    visible: Theme.widgetClockStyle === 0
                    anchors.centerIn: parent
                    spacing: -6
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: widgetsLayer.dHour; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 36; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: widgetsLayer.dMin; color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 36; font.bold: true }
                }

                // Estilo 1: Reloj Analógico Orbital
                Canvas {
                    id: analogClockCanvas
                    visible: Theme.widgetClockStyle === 1
                    anchors.fill: parent
                    property string tickTrigger: widgetsLayer.dHour + ":" + widgetsLayer.dMin + ":" + (new Date()).getSeconds()
                    Timer { interval: 1000; repeat: true; running: analogClockCanvas.visible; onTriggered: analogClockCanvas.requestPaint() }
                    onVisibleChanged: if (visible) requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const cx = width / 2, cy = height / 2, R = 68;
                        ctx.beginPath();
                        ctx.arc(cx, cy, R, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80);
                        ctx.fill();
                        ctx.lineWidth = 1.8;
                        ctx.strokeStyle = clkHov.hovered ? Theme.accent : Theme.borderSubtle;
                        ctx.stroke();
                        for (let m = 0; m < 12; m++) {
                            const a = (m / 12) * Math.PI * 2 - Math.PI / 2;
                            ctx.beginPath();
                            ctx.arc(cx + Math.cos(a) * (R - 9), cy + Math.sin(a) * (R - 9), m % 3 === 0 ? 2.4 : 1.2, 0, Math.PI * 2);
                            ctx.fillStyle = m % 3 === 0 ? Theme.accentLight : Theme.textMuted;
                            ctx.fill();
                        }
                        const d = new Date();
                        const secA = (d.getSeconds() / 60) * Math.PI * 2 - Math.PI / 2;
                        const minA = ((d.getMinutes() + d.getSeconds() / 60) / 60) * Math.PI * 2 - Math.PI / 2;
                        const hrA = (((d.getHours() % 12) + d.getMinutes() / 60) / 12) * Math.PI * 2 - Math.PI / 2;
                        ctx.lineCap = "round";
                        ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(hrA) * 34, cy + Math.sin(hrA) * 34); ctx.lineWidth = 4.5; ctx.strokeStyle = Theme.textPrimary; ctx.stroke();
                        ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(minA) * 50, cy + Math.sin(minA) * 50); ctx.lineWidth = 3; ctx.strokeStyle = Theme.accentLight; ctx.stroke();
                        ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(secA) * 56, cy + Math.sin(secA) * 56); ctx.lineWidth = 1.5; ctx.strokeStyle = Theme.accent; ctx.stroke();
                        ctx.beginPath(); ctx.arc(cx, cy, 4, 0, Math.PI * 2); ctx.fillStyle = Theme.accent; ctx.fill();
                    }
                }

                // Estilo 2: Tipográfico Gigante Sin Caja (Flotante puro)
                Column {
                    visible: Theme.widgetClockStyle === 2
                    anchors.centerIn: parent
                    spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: widgetsLayer.dHour + ":" + widgetsLayer.dMin
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 48
                        font.weight: Font.Light
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: widgetsLayer.dDate
                        color: Theme.accentLight
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                    }
                }

                // Botón cambiar estilo de reloj (3 estilos)
                Rectangle {
                    visible: Theme.widgetEditMode || clkHov.hovered
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: -6
                    width: 68; height: 20; radius: 10; z: 35
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.94)
                    border.width: 1; border.color: Theme.accent
                    Text {
                        anchors.centerIn: parent
                        text: "Estilo " + (Theme.widgetClockStyle + 1) + "/3"
                        color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Theme.widgetClockStyle = (Theme.widgetClockStyle + 1) % 3;
                            Theme.settingsChanged();
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetClockScale
                    onUnpinRequested: { Theme.widgetClockPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetClockScale = ns; }
                }
            }

            // 2. Tarjeta Bento M3 Gauges CPU/RAM/Energía (arrastrable)
            Rectangle {
                id: wTelemetry
                scale: Theme.widgetTelemetryScale
                visible: Theme.desktopClockEnabled && Theme.widgetTelemetryPinned
                width: 256
                height: 92
                x: Theme.widgetTelemetryX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetTelemetryX) : 0
                y: Theme.widgetTelemetryY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetTelemetryY) : (widgetsLayer.height - height)
                radius: 28
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.78)
                border.width: 1
                border.color: telHov.hovered ? Theme.accent : Theme.borderSubtle

                HoverHandler { id: telHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode
                    cursorShape: Qt.SizeAllCursor
                    drag.target: wTelemetry
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wTelemetry.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wTelemetry.height)
                    onReleased: { Theme.widgetTelemetryX = wTelemetry.x; Theme.widgetTelemetryY = wTelemetry.y; Theme.settingsChanged(); }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 16

                    Repeater {
                        model: [
                            { lbl: "CPU", val: Theme.cpuPct + "%", pct: Theme.cpuPct / 100, col: Theme.accent.toString() },
                            { lbl: "RAM", val: Theme.ramPct + "%", pct: Theme.ramPct / 100, col: "#34d399" },
                            { lbl: "ENERGÍA", val: Theme.batteryPct, pct: 0.85, col: Theme.accentLight.toString() }
                        ]
                        delegate: Item {
                            required property var modelData
                            width: 62; height: 66

                            Canvas {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 52; height: 52
                                property real frac: Math.max(0.05, Math.min(1.0, modelData.pct))
                                property string ringCol: modelData.col
                                onFracChanged: requestPaint()
                                onRingColChanged: requestPaint()
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    const cx = width / 2, cy = height / 2, r = 21;
                                    ctx.lineWidth = 5;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = "rgba(255,255,255,0.12)";
                                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke();
                                    ctx.strokeStyle = ringCol;
                                    ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac); ctx.stroke();
                                }
                                Text { anchors.centerIn: parent; text: modelData.val; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true }
                            }
                            Text { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.lbl; color: Theme.textMuted; font.pixelSize: 9; font.bold: true }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetTelemetryScale
                    onUnpinRequested: { Theme.widgetTelemetryPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetTelemetryScale = ns; }
                }
            }

            // 3. Widget M3 Expressive Clima Orgánico (arrastrable)
            // 3. Widget de Clima Orgánico (Nube / Sol / Lluvia animada sin caja rectangular)
            Item {
                id: wWeather
                scale: Theme.widgetWeatherScale
                visible: Theme.desktopClockEnabled && Theme.widgetWeatherPinned
                width: 196
                height: 146
                x: Theme.widgetWeatherX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetWeatherX) : 16
                y: Theme.widgetWeatherY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetWeatherY) : 20
                property int rainTick: 0
                property int weatherMode: 0 // 0=Auto/Sol+Nube, 1=Soleado, 2=Lluvia

                Timer {
                    interval: 90
                    repeat: true
                    running: wWeather.visible && wWeather.weatherMode === 2
                    onTriggered: { wWeather.rainTick = (wWeather.rainTick + 1) % 24; weatherCanvas.requestPaint(); }
                }

                HoverHandler { id: weaHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode
                    cursorShape: Qt.SizeAllCursor
                    drag.target: wWeather
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wWeather.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wWeather.height)
                    onReleased: { Theme.widgetWeatherX = desktopWin.snap20(wWeather.x); Theme.widgetWeatherY = desktopWin.snap20(wWeather.y); Theme.settingsChanged(); }
                }

                Canvas {
                    id: weatherCanvas
                    anchors.fill: parent
                    property color sfCol: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.86)
                    property color acCol: Theme.accent
                    onSfColChanged: requestPaint()
                    onAcColChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        // Sol radiante (visible en modo 0 y 1)
                        if (wWeather.weatherMode !== 2) {
                            const sx = 128, sy = 44;
                            const grd = ctx.createRadialGradient(sx, sy, 6, sx, sy, 36);
                            grd.addColorStop(0, "#fde047");
                            grd.addColorStop(0.55, "rgba(251, 191, 36, 0.45)");
                            grd.addColorStop(1, "rgba(251, 191, 36, 0)");
                            ctx.fillStyle = grd;
                            ctx.beginPath(); ctx.arc(sx, sy, 36, 0, Math.PI * 2); ctx.fill();
                            ctx.fillStyle = "#facc15";
                            ctx.beginPath(); ctx.arc(sx, sy, 19, 0, Math.PI * 2); ctx.fill();
                        }
                        // Nube orgánica multicapa
                        if (wWeather.weatherMode !== 1) {
                            ctx.beginPath();
                            ctx.arc(62, 68, 26, 0, Math.PI * 2);
                            ctx.arc(94, 54, 32, 0, Math.PI * 2);
                            ctx.arc(130, 66, 26, 0, Math.PI * 2);
                            ctx.arc(96, 82, 28, 0, Math.PI * 2);
                            ctx.fillStyle = sfCol;
                            ctx.fill();
                            ctx.lineWidth = weaHov.hovered ? 2 : 1.3;
                            ctx.strokeStyle = weaHov.hovered ? Theme.accent : Qt.rgba(1, 1, 1, 0.22);
                            ctx.stroke();
                        }
                        // Gotas de lluvia animadas (modo 2)
                        if (wWeather.weatherMode === 2) {
                            ctx.strokeStyle = "#38bdf8";
                            ctx.lineWidth = 2.4;
                            ctx.lineCap = "round";
                            const drops = [56, 78, 100, 122, 140];
                            for (let i = 0; i < drops.length; i++) {
                                const dy = 104 + ((wWeather.rainTick * 2 + i * 7) % 24);
                                ctx.beginPath();
                                ctx.moveTo(drops[i], dy);
                                ctx.lineTo(drops[i] - 4, dy + 10);
                                ctx.stroke();
                            }
                        }
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 28
                    spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Theme.tempStr
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 28
                        font.bold: true
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: wWeather.weatherMode === 1 ? "Soleado" : (wWeather.weatherMode === 2 ? "Lluvia" : "Parcial")
                        color: Theme.accentLight
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !Theme.widgetEditMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        wWeather.weatherMode = (wWeather.weatherMode + 1) % 3;
                        weatherCanvas.requestPaint();
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetWeatherScale
                    onUnpinRequested: { Theme.widgetWeatherPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetWeatherScale = ns; }
                }
            }

            // 4. Widget M3 Fecha Cuadrada Redondeada (arrastrable)
            Rectangle {
                id: wDate
                scale: Theme.widgetDateScale
                visible: Theme.desktopClockEnabled && Theme.widgetDatePinned
                width: 96
                height: 96
                x: Theme.widgetDateX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetDateX) : (widgetsLayer.width - width - 42)
                y: Theme.widgetDateY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetDateY) : 182
                radius: 26
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: dtHov.hovered ? Theme.accent : Theme.borderSubtle

                HoverHandler { id: dtHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode
                    cursorShape: Qt.SizeAllCursor
                    drag.target: wDate
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wDate.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wDate.height)
                    onReleased: { Theme.widgetDateX = wDate.x; Theme.widgetDateY = wDate.y; Theme.settingsChanged(); }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: String(new Date().getDate()); color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 34; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: widgetsLayer.dDate.split(" ").pop(); color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetDateScale
                    onUnpinRequested: { Theme.widgetDatePinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetDateScale = ns; }
                }
            }

            // 5. Widget de Música Vinilo Giratorio + Ondas de Audio Animadas (arrastrable)
            Item {
                id: wMedia
                scale: Theme.widgetMediaScale
                visible: Theme.desktopClockEnabled && Theme.widgetMediaPinned
                width: 288
                height: 110
                x: Theme.widgetMediaX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetMediaX) : 0
                y: Theme.widgetMediaY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetMediaY) : 156
                property int wavePhase: 0
                readonly property bool playing: Boolean(widgetsLayer.mprisPlayer && widgetsLayer.mprisPlayer.isPlaying)

                Timer {
                    interval: 120
                    repeat: true
                    running: wMedia.visible && wMedia.playing
                    onTriggered: wMedia.wavePhase = (wMedia.wavePhase + 1) % 12
                }

                HoverHandler { id: medHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode
                    cursorShape: Qt.SizeAllCursor
                    drag.target: wMedia
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wMedia.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wMedia.height)
                    onReleased: { Theme.widgetMediaX = desktopWin.snap20(wMedia.x); Theme.widgetMediaY = desktopWin.snap20(wMedia.y); Theme.settingsChanged(); }
                }

                // Cápsula principal orgánica detrás del vinilo
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 36
                    height: 86
                    radius: 43
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.86)
                    border.width: 1.2
                    border.color: medHov.hovered ? Theme.accent : Theme.borderSubtle

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 48
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5

                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: widgetsLayer.mprisPlayer ? (widgetsLayer.mprisPlayer.trackTitle || "Reproduciendo") : "Sin música"
                            color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true
                        }

                        // Ondas de sonido animadas
                        Row {
                            height: 18
                            spacing: 3
                            Repeater {
                                model: 14
                                delegate: Rectangle {
                                    required property int index
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    radius: 1.5
                                    color: index % 2 === 0 ? Theme.accent : Theme.accentLight
                                    height: wMedia.playing
                                        ? (4 + Math.abs(Math.sin((wMedia.wavePhase + index) * 0.7)) * 14)
                                        : (4 + (index % 4) * 2.5)
                                    Behavior on height { NumberAnimation { duration: 110 } }
                                }
                            }
                        }

                        Row {
                            spacing: 12
                            Text {
                                text: "󰒮"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 14
                                MouseArea { anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor; onClicked: if (widgetsLayer.mprisPlayer) widgetsLayer.mprisPlayer.previous() }
                            }
                            Text {
                                text: wMedia.playing ? "󰏤" : "󰐊"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 15
                                MouseArea { anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor; onClicked: if (widgetsLayer.mprisPlayer) widgetsLayer.mprisPlayer.togglePlaying() }
                            }
                            Text {
                                text: "󰒭"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 14
                                MouseArea { anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor; onClicked: if (widgetsLayer.mprisPlayer) widgetsLayer.mprisPlayer.next() }
                            }
                        }
                    }
                }

                // Disco Vinilo Giratorio Sobresaliente
                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 80; height: 80; radius: 40
                    color: "#090d16"
                    border.width: 2; border.color: Theme.accent
                    RotationAnimation on rotation {
                        from: 0; to: 360; duration: 6000; loops: Animation.Infinite; running: wMedia.visible && wMedia.playing
                    }
                    Rectangle { anchors.centerIn: parent; width: 52; height: 52; radius: 26; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14) }
                    Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: Theme.accent }
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "#090d16" }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetMediaScale
                    onUnpinRequested: { Theme.widgetMediaPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetMediaScale = ns; }
                }
            }

            // 6. Widget M3 Calendario Mini (arrastrable)
            Rectangle {
                id: wCalendar
                scale: Theme.widgetCalendarScale
                visible: Theme.desktopClockEnabled && Theme.widgetCalendarPinned
                width: 214
                height: 196
                x: Theme.widgetCalendarX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetCalendarX) : (widgetsLayer.width - width - 16)
                y: Theme.widgetCalendarY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetCalendarY) : 296
                radius: 26
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: calHov.hovered ? Theme.accent : Theme.borderSubtle

                HoverHandler { id: calHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wCalendar
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wCalendar.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wCalendar.height)
                    onReleased: { Theme.widgetCalendarX = wCalendar.x; Theme.widgetCalendarY = wCalendar.y; Theme.settingsChanged(); }
                }

                Column {
                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                    Text {
                        text: Qt.formatDate(new Date(), "MMMM yyyy").toUpperCase()
                        color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true
                    }
                    Grid {
                        width: parent.width; columns: 7; spacing: 4
                        Repeater {
                            model: ["L", "M", "X", "J", "V", "S", "D"]
                            delegate: Text { required property string modelData; width: 22; horizontalAlignment: Text.AlignHCenter; text: modelData; color: Theme.textMuted; font.pixelSize: 9; font.bold: true }
                        }
                        Repeater {
                            model: 28
                            delegate: Rectangle {
                                required property int index
                                readonly property int dayNum: index + 1
                                readonly property bool isToday: dayNum === new Date().getDate()
                                width: 22; height: 22; radius: 11
                                color: isToday ? Theme.accent : "transparent"
                                Text { anchors.centerIn: parent; text: dayNum; color: isToday ? "#090d16" : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: isToday }
                            }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetCalendarScale
                    onUnpinRequested: { Theme.widgetCalendarPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetCalendarScale = ns; }
                }
            }

            // 7. Widget M3 Red & WiFi (arrastrable)
            Rectangle {
                id: wNetwork
                scale: Theme.widgetNetworkScale
                visible: Theme.desktopClockEnabled && Theme.widgetNetworkPinned
                width: 210
                height: 76
                x: Theme.widgetNetworkX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetNetworkX) : 16
                y: Theme.widgetNetworkY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetNetworkY) : 264
                radius: 24
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: netHov.hovered ? Theme.accent : Theme.borderSubtle

                HoverHandler { id: netHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wNetwork
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wNetwork.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wNetwork.height)
                    onReleased: { Theme.widgetNetworkX = wNetwork.x; Theme.widgetNetworkY = wNetwork.y; Theme.settingsChanged(); }
                }

                Row {
                    anchors.fill: parent; anchors.margins: 14; spacing: 12
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40; height: 40; radius: 20; color: Theme.accentSoft
                        Text { anchors.centerIn: parent; text: Theme.wifiEnabled ? "󰖩" : "󰖪"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 18 }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 56
                        Text { width: parent.width; elide: Text.ElideRight; text: Theme.wifiSsid || "Conectado"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                        Text { text: Theme.vpnActive ? "VPN Activa" : "Red • Online"; color: "#34d399"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetNetworkScale
                    onUnpinRequested: { Theme.widgetNetworkPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetNetworkScale = ns; }
                }
            }

            // 8. Widget M3 Audio & Brillo (arrastrable)
            Rectangle {
                id: wAudio
                scale: Theme.widgetAudioScale
                visible: Theme.desktopClockEnabled && Theme.widgetAudioPinned
                width: 224
                height: 84
                x: Theme.widgetAudioX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetAudioX) : 16
                y: Theme.widgetAudioY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetAudioY) : 352
                radius: 24
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: audHov.hovered ? Theme.accent : Theme.borderSubtle

                HoverHandler { id: audHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wAudio
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wAudio.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wAudio.height)
                    onReleased: { Theme.widgetAudioX = wAudio.x; Theme.widgetAudioY = wAudio.y; Theme.settingsChanged(); }
                }

                Column {
                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                    Row {
                        width: parent.width; spacing: 8
                        Text { text: Theme.muted ? "󰝟" : "󰕾"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 54; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.12)
                            Rectangle { width: parent.width * Math.max(0.05, Theme.volumePct / 100); height: 6; radius: 3; color: Theme.accent }
                        }
                        Text { text: Theme.volumePct + "%"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10 }
                    }
                    Row {
                        width: parent.width; spacing: 8
                        Text { text: "󰃠"; color: "#facc15"; font.family: Theme.fontMono; font.pixelSize: 14 }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 54; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.12)
                            Rectangle { width: parent.width * Math.max(0.05, Theme.brightnessPct / 100); height: 6; radius: 3; color: "#facc15" }
                        }
                        Text { text: Theme.brightnessPct + "%"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10 }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetAudioScale
                    onUnpinRequested: { Theme.widgetAudioPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetAudioScale = ns; }
                }
            }

            // 9. Widget M3 Notas Rápidas (arrastrable)
            // 9. Nota Adhesiva Interactiva tipo Post-It (editable directamente en escritorio)
            Item {
                id: wNotes
                scale: Theme.widgetNotesScale
                visible: Theme.desktopClockEnabled && Theme.widgetNotesPinned
                width: 214
                height: 196
                x: Theme.widgetNotesX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetNotesX) : 254
                y: Theme.widgetNotesY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetNotesY) : (widgetsLayer.height - height)
                readonly property bool darkNote: Theme.stickyNoteColor === "#18181b"

                HoverHandler { id: notHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wNotes
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wNotes.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wNotes.height)
                    onReleased: { Theme.widgetNotesX = desktopWin.snap20(wNotes.x); Theme.widgetNotesY = desktopWin.snap20(wNotes.y); Theme.settingsChanged(); }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 6
                    rotation: -1.5
                    radius: 8
                    color: Theme.stickyNoteColor
                    border.width: 1
                    border.color: wNotes.darkNote ? Theme.accent : Qt.rgba(0, 0, 0, 0.16)

                    // Esquina doblada superior derecha
                    Rectangle {
                        anchors.top: parent.top; anchors.right: parent.right
                        width: 20; height: 20
                        color: Qt.rgba(0, 0, 0, 0.14)
                    }

                    Column {
                        anchors.fill: parent; anchors.margins: 12; spacing: 8
                        Row {
                            width: parent.width; spacing: 6
                            Text { text: "󰐃"; color: wNotes.darkNote ? Theme.accentLight : "#78350f"; font.family: Theme.fontMono; font.pixelSize: 13 }
                            Text { text: "Nota Post-It"; color: wNotes.darkNote ? "#f8fafc" : "#1e293b"; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                            Item { width: parent.width - 142; height: 1 }
                            Repeater {
                                model: ["#fef08a", "#fecdd3", "#bbf7d0", "#18181b"]
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 12; height: 12; radius: 6; color: modelData
                                    border.width: Theme.stickyNoteColor === modelData ? 1.5 : 1
                                    border.color: wNotes.darkNote ? "#ffffff" : "#090d16"
                                    MouseArea {
                                        anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor
                                        onClicked: { Theme.stickyNoteColor = modelData; Theme.settingsChanged(); }
                                    }
                                }
                            }
                        }

                        TextEdit {
                            width: parent.width
                            height: parent.height - 28
                            wrapMode: TextEdit.Wrap
                            readOnly: Theme.widgetEditMode
                            text: Theme.stickyNoteText
                            color: wNotes.darkNote ? "#f4f4f5" : "#18181b"
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            onTextChanged: {
                                if (Theme.stickyNoteText !== text) {
                                    Theme.stickyNoteText = text;
                                    Theme.settingsChanged();
                                }
                            }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetNotesScale
                    onUnpinRequested: { Theme.widgetNotesPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetNotesScale = ns; }
                }
            }

            // 10. Widget GPU & Térmica (arrastrable y escalable)
            Rectangle {
                id: wGpu
                scale: Theme.widgetGpuScale
                visible: Theme.desktopClockEnabled && Theme.widgetGpuPinned
                width: 246
                height: 114
                x: Theme.widgetGpuX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetGpuX) : 0
                y: Theme.widgetGpuY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetGpuY) : 20
                radius: 26
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: gpuHov.hovered ? Theme.accent : Theme.borderSubtle

                HoverHandler { id: gpuHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wGpu
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wGpu.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wGpu.height)
                    onReleased: { Theme.widgetGpuX = wGpu.x; Theme.widgetGpuY = wGpu.y; Theme.settingsChanged(); }
                }

                Column {
                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                    Row {
                        width: parent.width; spacing: 8
                        Text { text: "󰢮"; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 15 }
                        Text {
                            width: parent.width - 78; elide: Text.ElideRight
                            text: Theme.gpuModel || "GPU Wayland"
                            color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true
                        }
                        Rectangle {
                            width: 48; height: 18; radius: 9; color: Theme.accentSoft
                            Text { anchors.centerIn: parent; text: Theme.tempStr; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 9; font.bold: true }
                        }
                    }
                    Row {
                        width: parent.width; spacing: 10
                        Text { text: "GPU " + Theme.gpuPct + "%"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 68; height: 7; radius: 3.5; color: Qt.rgba(1, 1, 1, 0.1)
                            Rectangle {
                                width: parent.width * Math.max(0.05, Theme.gpuPct / 100.0); height: 7; radius: 3.5
                                color: Theme.gpuPct >= 80 ? "#f43f5e" : "#34d399"
                            }
                        }
                    }
                    Text {
                        text: "Perfil: " + (Theme.gameModeActive ? "Modo Juego" : Theme.powerProfile)
                        color: Theme.gameModeActive ? "#34d399" : Theme.textMuted
                        font.family: Theme.fontMono; font.pixelSize: 10
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetGpuScale
                    onUnpinRequested: { Theme.widgetGpuPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetGpuScale = ns; }
                }
            }

            // 11. Widget Accesos Aphelio (Store / Doctor / Connect / Kitty)
            Rectangle {
                id: wShortcuts
                scale: Theme.widgetShortcutsScale
                visible: Theme.desktopClockEnabled && Theme.widgetShortcutsPinned
                width: 244
                height: 116
                x: Theme.widgetShortcutsX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetShortcutsX) : 264
                y: Theme.widgetShortcutsY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetShortcutsY) : 20
                radius: 26
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: scHov.hovered ? Theme.accent : Theme.borderSubtle

                HoverHandler { id: scHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wShortcuts
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wShortcuts.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wShortcuts.height)
                    onReleased: { Theme.widgetShortcutsX = wShortcuts.x; Theme.widgetShortcutsY = wShortcuts.y; Theme.settingsChanged(); }
                }

                Column {
                    anchors.fill: parent; anchors.margins: 12; spacing: 8
                    Text { text: "󱓞  Accesos Aphelio"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                    Grid {
                        width: parent.width; columns: 2; columnSpacing: 8; rowSpacing: 8
                        Repeater {
                            model: [
                                { title: "Store",   glyph: "󰏗", cmd: ["aphelio-store"] },
                                { title: "Doctor",  glyph: "󰓅", cmd: ["aphelio-doctor"] },
                                { title: "Connect", glyph: "󰄜", cmd: ["aphelio-connect"] },
                                { title: "Kitty",   glyph: "󰆍", cmd: ["kitty"] }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: (parent.width - 8) / 2; height: 32; radius: 10
                                color: scItHov.hovered ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1; border.color: scItHov.hovered ? Theme.accent : Theme.borderSubtle
                                Row {
                                    anchors.centerIn: parent; spacing: 5
                                    Text { text: modelData.glyph; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    Text { text: modelData.title; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                }
                                HoverHandler { id: scItHov }
                                MouseArea {
                                    anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached(modelData.cmd)
                                }
                            }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetShortcutsScale
                    onUnpinRequested: { Theme.widgetShortcutsPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetShortcutsScale = ns; }
                }
            }

            // 12. Widget Modo Juego (interactivo directo en escritorio)
            Rectangle {
                id: wGame
                scale: Theme.widgetGameScale
                visible: Theme.desktopClockEnabled && Theme.widgetGamePinned
                width: 244
                height: 112
                x: Theme.widgetGameX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetGameX) : 524
                y: Theme.widgetGameY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetGameY) : 20
                radius: 26
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: Theme.gameModeActive ? "#34d399" : (gmHov.hovered ? Theme.accent : Theme.borderSubtle)

                HoverHandler { id: gmHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wGame
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wGame.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wGame.height)
                    onReleased: { Theme.widgetGameX = wGame.x; Theme.widgetGameY = wGame.y; Theme.settingsChanged(); }
                }

                Column {
                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                    Row {
                        width: parent.width; spacing: 8
                        Text { text: "󰊗"; color: Theme.gameModeActive ? "#34d399" : Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 16 }
                        Text { text: "Modo Juego"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true; width: parent.width - 78 }
                        Text {
                            text: Theme.gameModeActive ? "ACTIVO" : "NORMAL"
                            color: Theme.gameModeActive ? "#34d399" : Theme.textMuted
                            font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                        }
                    }
                    Text {
                        text: "CPU " + Theme.cpuPct + "% • GPU " + Theme.gpuPct + "% • " + Theme.tempStr
                        color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10
                    }
                    Rectangle {
                        width: parent.width; height: 30; radius: 12
                        color: Theme.gameModeActive ? "#34d399" : Theme.accentSoft
                        border.width: 1; border.color: Theme.gameModeActive ? "#6ee7b7" : Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: Theme.gameModeActive ? "Desactivar Modo Juego" : "Activar Máximo Rendimiento"
                            color: Theme.gameModeActive ? "#090d16" : Theme.accentLight
                            font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Theme.gameModeActive = !Theme.gameModeActive;
                                Theme.turboActive = Theme.gameModeActive;
                                Theme.powerProfile = Theme.gameModeActive ? "performance" : "balanced";
                                Theme.dndActive = Theme.gameModeActive;
                                Theme.animScale = Theme.gameModeActive ? 0.4 : 1.0;
                                Theme.settingsChanged();
                                const mode = Theme.gameModeActive ? "on" : "off";
                                Quickshell.execDetached(["bash", "-c", "sudo -n /usr/local/bin/aphelio-gamemode " + mode + " 2>/dev/null || /usr/local/bin/aphelio-gamemode " + mode + " 2>/dev/null || powerprofilesctl set " + Theme.powerProfile + " 2>/dev/null || true"]);
                                Theme.notify("Modo Juego", Theme.gameModeActive ? "Modo Juego activado" : "Modo Juego desactivado", Theme.gameModeActive ? "CPU/GPU en performance y notificaciones silenciadas." : "Perfil balanceado restaurado.");
                            }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetGameScale
                    onUnpinRequested: { Theme.widgetGamePinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetGameScale = ns; }
                }
            }

            // 13. Widget Pomodoro / Enfoque 25:00
            Rectangle {
                id: wPomodoro
                scale: Theme.widgetPomodoroScale
                visible: Theme.desktopClockEnabled && Theme.widgetPomodoroPinned
                width: 236
                height: 112
                x: Theme.widgetPomodoroX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetPomodoroX) : 506
                y: Theme.widgetPomodoroY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetPomodoroY) : (widgetsLayer.height - height)
                radius: 26
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                border.width: 1
                border.color: pmHov.hovered ? Theme.accent : Theme.borderSubtle

                property int pomoSec: 1500
                property bool pomoRunning: false

                Timer {
                    interval: 1000
                    repeat: true
                    running: wPomodoro.pomoRunning
                    onTriggered: {
                        if (wPomodoro.pomoSec > 0) {
                            wPomodoro.pomoSec -= 1;
                        } else {
                            wPomodoro.pomoRunning = false;
                            Theme.notify("Enfoque Pomodoro", "Sesión completada", "Toma un descanso de 5 minutos.");
                        }
                    }
                }

                HoverHandler { id: pmHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wPomodoro
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wPomodoro.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wPomodoro.height)
                    onReleased: { Theme.widgetPomodoroX = wPomodoro.x; Theme.widgetPomodoroY = wPomodoro.y; Theme.settingsChanged(); }
                }

                Column {
                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                    Row {
                        width: parent.width; spacing: 8
                        Text { text: "󱎫"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 15 }
                        Text { text: "Enfoque Pomodoro"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                    }
                    Row {
                        width: parent.width; spacing: 10
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 108
                            text: String(Math.floor(wPomodoro.pomoSec / 60)).padStart(2, "0") + ":" + String(wPomodoro.pomoSec % 60).padStart(2, "0")
                            color: wPomodoro.pomoRunning ? "#34d399" : Theme.textPrimary
                            font.family: Theme.fontMono; font.pixelSize: 22; font.bold: true
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 48; height: 28; radius: 10; color: Theme.accent
                            Text { anchors.centerIn: parent; text: wPomodoro.pomoRunning ? "Pausa" : "Iniciar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                            MouseArea { anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor; onClicked: wPomodoro.pomoRunning = !wPomodoro.pomoRunning }
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 40; height: 28; radius: 10; color: Qt.rgba(1, 1, 1, 0.08)
                            Text { anchors.centerIn: parent; text: "25m"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10 }
                            MouseArea { anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor; onClicked: { wPomodoro.pomoRunning = false; wPomodoro.pomoSec = 1500; } }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetPomodoroScale
                    onUnpinRequested: { Theme.widgetPomodoroPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetPomodoroScale = ns; }
                }
            }

            // 13. Galería de Fotos Polaroid Apilada (con selector de carpeta de fotos)
            Item {
                id: wGallery
                scale: Theme.widgetGalleryScale
                visible: Theme.desktopClockEnabled && Theme.widgetGalleryPinned
                width: 210
                height: 224
                x: Theme.widgetGalleryX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetGalleryX) : 320
                y: Theme.widgetGalleryY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetGalleryY) : 80
                property int photoIdx: 0
                property var customPhotos: []
                readonly property var photoItems: customPhotos.length > 0 ? customPhotos : ((Theme.folderWallpapers || []).filter(x => !x.isVideo).map(x => x.path))
                readonly property string curPhoto: photoItems.length > 0 ? photoItems[photoIdx % photoItems.length] : Theme.currentWallpaper

                function scanGalleryFolder() {
                    const dir = String(Theme.widgetGalleryFolder || "").trim();
                    if (!dir) { customPhotos = []; return; }
                    const q = dir.replace(/'/g, "'\\''");
                    galScanProc.command = ["bash", "-c", "find '" + q + "' -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) 2>/dev/null | sort | head -n 60"];
                    galScanProc.running = true;
                }

                Component.onCompleted: scanGalleryFolder()
                Connections {
                    target: Theme
                    function onWidgetGalleryFolderChanged() { wGallery.scanGalleryFolder(); }
                }

                Process {
                    id: galScanProc
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const arr = text.trim().split("\n").map(s => s.trim()).filter(s => s.length > 0);
                            wGallery.customPhotos = arr;
                            wGallery.photoIdx = 0;
                        }
                    }
                }

                Process {
                    id: galPickProc
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const p = text.trim();
                            if (p.length > 0) {
                                Theme.widgetGalleryFolder = p;
                                Theme.settingsChanged();
                            }
                        }
                    }
                }

                HoverHandler { id: galHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wGallery
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wGallery.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wGallery.height)
                    onReleased: { Theme.widgetGalleryX = desktopWin.snap20(wGallery.x); Theme.widgetGalleryY = desktopWin.snap20(wGallery.y); Theme.settingsChanged(); }
                }

                // Tarjeta trasera inclinada para efecto pila Polaroid
                Rectangle {
                    anchors.centerIn: parent
                    width: 184; height: 196; radius: 18; rotation: 5.5
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.72)
                    border.width: 1; border.color: Theme.borderSubtle
                }

                // Marco Polaroid frontal
                Rectangle {
                    anchors.centerIn: parent
                    width: 186; height: 200; radius: 18; rotation: -2.2
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.92)
                    border.width: 1.5; border.color: galHov.hovered ? Theme.accent : Theme.borderSubtle

                    Column {
                        anchors.fill: parent; anchors.margins: 10; spacing: 8
                        Rectangle {
                            width: parent.width; height: 146; radius: 12; clip: true; color: "#0b0f18"
                            Image {
                                anchors.fill: parent
                                source: wGallery.curPhoto ? ("file://" + wGallery.curPhoto) : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            MouseArea {
                                anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (wGallery.photoItems.length > 0) wGallery.photoIdx = (wGallery.photoIdx + 1) % wGallery.photoItems.length;
                                }
                            }
                        }
                        Row {
                            width: parent.width; spacing: 4
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 78; elide: Text.ElideRight
                                text: wGallery.curPhoto ? Theme.cleanWallName(wGallery.curPhoto) : "Galería"
                                color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true
                            }
                            Rectangle {
                                width: 24; height: 20; radius: 10; color: Qt.rgba(1, 1, 1, 0.10)
                                Text { anchors.centerIn: parent; text: "󰉋"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 11 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (galPickProc.running) return;
                                        const cur = String(Theme.widgetGalleryFolder || "/usr/share/aphelio/assets/wallpapers").replace(/'/g, "'\\''");
                                        galPickProc.command = ["bash", "-c", "QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME=kde python3 - '" + cur + "' <<'PY'\nimport sys\nfrom PySide6.QtWidgets import QApplication, QFileDialog\napp = QApplication(sys.argv)\nd = QFileDialog.getExistingDirectory(None, 'Elegir carpeta de fotos para Galería', sys.argv[1])\nif d: print(d)\nPY"];
                                        galPickProc.running = true;
                                    }
                                }
                            }
                            Rectangle {
                                width: 46; height: 20; radius: 10; color: Theme.accentSoft
                                border.width: 1; border.color: Theme.accent
                                Text { anchors.centerIn: parent; text: "Usar"; color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 9; font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor
                                    onClicked: if (wGallery.curPhoto) Theme.applyWallpaper(wGallery.curPhoto)
                                }
                            }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetGalleryScale
                    onUnpinRequested: { Theme.widgetGalleryPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetGalleryScale = ns; }
                }
            }

            // 14. Visualizador de Ondas de Audio Transparente (solo activo con audio real, estirable en ancho y alto)
            Item {
                id: wVisualizer
                visible: Theme.desktopClockEnabled && Theme.widgetVisualizerPinned
                width: Theme.widgetVisualizerW
                height: Theme.widgetVisualizerH
                x: Theme.widgetVisualizerX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetVisualizerX) : 40
                y: Theme.widgetVisualizerY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetVisualizerY) : (widgetsLayer.height - height - 20)
                property int tick: 0
                readonly property bool activePlay: Theme.audioStreamActive || Boolean(widgetsLayer.mprisPlayer && widgetsLayer.mprisPlayer.isPlaying)
                opacity: (activePlay || Theme.widgetEditMode) ? (activePlay ? 1.0 : 0.45) : 0.0
                Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                Timer {
                    interval: 70
                    repeat: true
                    running: wVisualizer.visible && (wVisualizer.activePlay || Theme.widgetEditMode)
                    onTriggered: wVisualizer.tick = (wVisualizer.tick + 1) % 120
                }

                HoverHandler { id: visHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wVisualizer
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wVisualizer.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wVisualizer.height)
                    onReleased: { Theme.widgetVisualizerX = desktopWin.snap20(wVisualizer.x); Theme.widgetVisualizerY = desktopWin.snap20(wVisualizer.y); Theme.settingsChanged(); }
                }

                Row {
                    id: visRow
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    readonly property int barCount: Math.max(16, Math.min(160, Math.floor((wVisualizer.width - 12) / 10)))
                    readonly property real dynBarW: Math.max(4, ((wVisualizer.width - 12) - (barCount - 1) * spacing) / barCount)
                    Repeater {
                        model: visRow.barCount
                        delegate: Rectangle {
                            required property int index
                            readonly property int totalBars: visRow.barCount
                            anchors.bottom: parent.bottom
                            width: visRow.dynBarW
                            radius: Math.max(2, visRow.dynBarW / 2)
                            readonly property real mid: (totalBars - 1) / 2.0
                            readonly property real distRatio: Math.abs(index - mid) / Math.max(1, mid)
                            readonly property int bandIdx: Math.min(23, Math.floor(distRatio * 23))
                            readonly property real fftVal: (Theme.audioBands && Theme.audioBands.length > bandIdx) ? (Number(Theme.audioBands[bandIdx] || 0) / 100.0) : 0
                            readonly property real env: 1.0 - distRatio * 0.45
                            height: (wVisualizer.activePlay || Theme.audioHasSignal)
                                ? Math.max(6, (wVisualizer.height - 10) * Math.max(0.06, fftVal * env))
                                : 6
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Theme.accentLight }
                                GradientStop { position: 1.0; color: Theme.accent }
                            }
                            Behavior on height { NumberAnimation { duration: 70 } }
                        }
                    }
                }

                // Marco y tirador libre ancho/alto en Modo Edición
                Rectangle {
                    visible: Theme.widgetEditMode
                    anchors.fill: parent; anchors.margins: -3; radius: 18; color: "transparent"
                    border.width: 1.5; border.color: Theme.accent
                    Rectangle {
                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: -6
                        width: 24; height: 24; radius: 12; color: "#f43f5e"
                        Text { anchors.centerIn: parent; text: "×"; color: "#ffffff"; font.bold: true; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetVisualizerPinned = false; Theme.settingsChanged(); } }
                    }
                    // Tirador libre para estirar ancho y alto por separado
                    Rectangle {
                        id: visResizeHandle
                        anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.margins: -6
                        width: 26; height: 26; radius: 13; color: Theme.accent; border.width: 1.5; border.color: "#ffffff"
                        Text { anchors.centerIn: parent; text: "↘"; color: "#090d16"; font.bold: true; font.pixelSize: 12 }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.SizeFDiagCursor
                            property real startX: 0; property real startY: 0
                            property real startW: 420; property real startH: 110
                            onPressed: function(m) {
                                const p = visResizeHandle.mapToItem(widgetsLayer, m.x, m.y);
                                startX = p.x; startY = p.y;
                                startW = Theme.widgetVisualizerW; startH = Theme.widgetVisualizerH;
                            }
                            onPositionChanged: function(m) {
                                const p = visResizeHandle.mapToItem(widgetsLayer, m.x, m.y);
                                Theme.widgetVisualizerW = Math.max(200, Math.min(widgetsLayer.width - wVisualizer.x, startW + (p.x - startX)));
                                Theme.widgetVisualizerH = Math.max(48, Math.min(280, startH + (p.y - startY)));
                            }
                            onReleased: Theme.settingsChanged()
                        }
                    }
                }
            }

            // 15. Orbe Radial Circular CPU/RAM/Temp (100% redondo)
            Item {
                id: wOrb
                scale: Theme.widgetOrbScale
                visible: Theme.desktopClockEnabled && Theme.widgetOrbPinned
                width: 156
                height: 156
                x: Theme.widgetOrbX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetOrbX) : 240
                y: Theme.widgetOrbY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetOrbY) : 220

                HoverHandler { id: orbHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wOrb
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wOrb.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wOrb.height)
                    onReleased: { Theme.widgetOrbX = desktopWin.snap20(wOrb.x); Theme.widgetOrbY = desktopWin.snap20(wOrb.y); Theme.settingsChanged(); }
                }

                Canvas {
                    id: orbCanvas
                    anchors.fill: parent
                    property int cpuV: Theme.cpuPct
                    property int ramV: Theme.ramPct
                    onCpuVChanged: requestPaint()
                    onRamVChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const cx = width / 2, cy = height / 2;
                        ctx.beginPath(); ctx.arc(cx, cy, 68, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.84);
                        ctx.fill();
                        ctx.lineWidth = 1.2; ctx.strokeStyle = orbHov.hovered ? Theme.accent : Theme.borderSubtle; ctx.stroke();
                        ctx.lineCap = "round";
                        // Track CPU
                        ctx.beginPath(); ctx.arc(cx, cy, 56, 0, Math.PI * 2); ctx.lineWidth = 7; ctx.strokeStyle = "rgba(255,255,255,0.08)"; ctx.stroke();
                        ctx.beginPath(); ctx.arc(cx, cy, 56, -Math.PI / 2, -Math.PI / 2 + (Math.PI * 2) * (Theme.cpuPct / 100)); ctx.lineWidth = 7; ctx.strokeStyle = Theme.accent; ctx.stroke();
                        // Track RAM
                        ctx.beginPath(); ctx.arc(cx, cy, 43, 0, Math.PI * 2); ctx.lineWidth = 6; ctx.strokeStyle = "rgba(255,255,255,0.08)"; ctx.stroke();
                        ctx.beginPath(); ctx.arc(cx, cy, 43, -Math.PI / 2, -Math.PI / 2 + (Math.PI * 2) * (Theme.ramPct / 100)); ctx.lineWidth = 6; ctx.strokeStyle = "#34d399"; ctx.stroke();
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.cpuPct + "%"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 18; font.bold: true }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.ramUsed; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetOrbScale
                    onUnpinRequested: { Theme.widgetOrbPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetOrbScale = ns; }
                }
            }

            // 16. Radar / Brújula Cósmica Circular (100% redondo)
            Item {
                id: wCompass
                scale: Theme.widgetCompassScale
                visible: Theme.desktopClockEnabled && Theme.widgetCompassPinned
                width: 148
                height: 148
                x: Theme.widgetCompassX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetCompassX) : 440
                y: Theme.widgetCompassY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetCompassY) : 220

                HoverHandler { id: cmpHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wCompass
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wCompass.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wCompass.height)
                    onReleased: { Theme.widgetCompassX = desktopWin.snap20(wCompass.x); Theme.widgetCompassY = desktopWin.snap20(wCompass.y); Theme.settingsChanged(); }
                }

                Rectangle {
                    anchors.fill: parent; anchors.margins: 8; radius: 66
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                    border.width: 1.5; border.color: cmpHov.hovered ? Theme.accent : Theme.borderSubtle
                    Rectangle { anchors.centerIn: parent; width: 88; height: 88; radius: 44; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08) }
                    Rectangle { anchors.centerIn: parent; width: 44; height: 44; radius: 22; color: Theme.accentSoft }
                    Item {
                        anchors.fill: parent
                        RotationAnimation on rotation { from: 0; to: 360; duration: 7000; loops: Animation.Infinite; running: wCompass.visible }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top; anchors.topMargin: 10
                            width: 8; height: 8; radius: 4; color: Theme.accent
                        }
                    }
                    Column {
                        anchors.centerIn: parent; spacing: 1
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "WS " + Theme.currentWorkspace; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.tempStr; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 10 }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetCompassScale
                    onUnpinRequested: { Theme.widgetCompassPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetCompassScale = ns; }
                }
            }

            // 17. Frase Zen Minimalista Sin Caja (tipografía flotante pura)
            Item {
                id: wQuote
                scale: Theme.widgetQuoteScale
                visible: Theme.desktopClockEnabled && Theme.widgetQuotePinned
                width: 280
                height: 76
                x: Theme.widgetQuoteX >= 0 ? Math.min(widgetsLayer.width - width, Theme.widgetQuoteX) : 340
                y: Theme.widgetQuoteY >= 0 ? Math.min(widgetsLayer.height - height, Theme.widgetQuoteY) : 380
                property int qIdx: 0
                readonly property var quotes: [
                    "Menos ruido, más precisión.",
                    "Construye algo que valga la pena.",
                    "Wayland puro · CachyOS Speed.",
                    "Enfoque absoluto, cero distracciones."
                ]

                HoverHandler { id: qHov }
                MouseArea {
                    anchors.fill: parent; enabled: Theme.widgetEditMode; cursorShape: Qt.SizeAllCursor; drag.target: wQuote
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wQuote.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(0, widgetsLayer.height - wQuote.height)
                    onReleased: { Theme.widgetQuoteX = desktopWin.snap20(wQuote.x); Theme.widgetQuoteY = desktopWin.snap20(wQuote.y); Theme.settingsChanged(); }
                }

                Column {
                    anchors.centerIn: parent; width: parent.width - 16; spacing: 4
                    Text {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                        text: "“" + wQuote.quotes[wQuote.qIdx % wQuote.quotes.length] + "”"
                        color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 15; font.italic: true; font.weight: Font.DemiBold
                    }
                    Text {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter
                        text: "APHELIO OS"
                        color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 9; font.letterSpacing: 3
                    }
                }
                MouseArea {
                    anchors.fill: parent; enabled: !Theme.widgetEditMode; cursorShape: Qt.PointingHandCursor
                    onClicked: wQuote.qIdx = (wQuote.qIdx + 1) % wQuote.quotes.length
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetQuoteScale
                    onUnpinRequested: { Theme.widgetQuotePinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetQuoteScale = ns; }
                }
            }

            // 14. LISTA TO-DO INTERACTIVA (Estilo Material 3)
            Rectangle {
                id: wTodo
                visible: Theme.widgetTodoPinned
                x: Theme.widgetTodoX >= 0 ? Theme.widgetTodoX : 420
                y: Theme.widgetTodoY >= 0 ? Theme.widgetTodoY : 120
                width: 246
                height: 220
                radius: 22
                scale: Theme.widgetTodoScale
                transformOrigin: Item.TopLeft
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.78)
                border.width: 1
                border.color: Theme.borderSubtle

                property var items: {
                    try { return JSON.parse(Theme.widgetTodoJson || "[]"); }
                    catch (e) { return []; }
                }

                function saveItems(arr) {
                    Theme.widgetTodoJson = JSON.stringify(arr);
                    Theme.settingsChanged();
                }

                MouseArea {
                    anchors.fill: parent
                    drag.target: parent
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wTodo.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(desktopWin.minWidgetY, widgetsLayer.height - wTodo.height)
                    onReleased: {
                        wTodo.x = desktopWin.snap20(wTodo.x);
                        wTodo.y = Math.max(desktopWin.minWidgetY, desktopWin.snap20(wTodo.y));
                        Theme.widgetTodoX = wTodo.x; Theme.widgetTodoY = wTodo.y; Theme.settingsChanged();
                    }
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Row {
                        width: parent.width
                        spacing: 6
                        Text { text: "󰄲"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 15 }
                        Text { text: "To-Do"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true }
                    }

                    Column {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: wTodo.items.slice(0, 4)
                            delegate: Row {
                                required property var modelData
                                required property int index
                                width: parent.width
                                spacing: 8
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 16; height: 16; radius: 8
                                    color: modelData.done ? Theme.accent : "transparent"
                                    border.width: 1.5
                                    border.color: modelData.done ? Theme.accent : Theme.textMuted
                                    Text {
                                        anchors.centerIn: parent
                                        visible: modelData.done
                                        text: "✓"
                                        color: "#090d16"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: !Theme.widgetEditMode
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const arr = wTodo.items.slice();
                                            arr[index].done = !arr[index].done;
                                            wTodo.saveItems(arr);
                                        }
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 24
                                    text: modelData.text
                                    color: modelData.done ? Theme.textMuted : Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.strikeout: modelData.done
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 10
                        color: Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: Theme.borderSubtle
                        TextInput {
                            id: todoInput
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            enabled: !Theme.widgetEditMode
                            onAccepted: {
                                const t = text.trim();
                                if (t.length > 0) {
                                    const arr = wTodo.items.slice();
                                    arr.unshift({ text: t, done: false });
                                    wTodo.saveItems(arr.slice(0, 6));
                                    text = "";
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "+ Añadir tarea y Enter..."
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                visible: todoInput.text.length === 0
                            }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetTodoScale
                    onUnpinRequested: { Theme.widgetTodoPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetTodoScale = ns; }
                }
            }

            // 15. PROGRESO DEL TIEMPO (Día / Semana / Mes / Año)
            Rectangle {
                id: wTimeProg
                visible: Theme.widgetTimeProgPinned
                x: Theme.widgetTimeProgX >= 0 ? Theme.widgetTimeProgX : 120
                y: Theme.widgetTimeProgY >= 0 ? Theme.widgetTimeProgY : 240
                width: 224
                height: 146
                radius: 20
                scale: Theme.widgetTimeProgScale
                transformOrigin: Item.TopLeft
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.78)
                border.width: 1
                border.color: Theme.borderSubtle

                property int pctDay: 50
                property int pctWeek: 50
                property int pctMonth: 50
                property int pctYear: 50
                property string yearLabel: "2026"

                function updatePcts() {
                    const now = new Date();
                    pctDay = Math.round(((now.getHours() * 60 + now.getMinutes()) / 1440) * 100);
                    const wd = (now.getDay() + 6) % 7;
                    pctWeek = Math.round(((wd + (now.getHours() / 24)) / 7) * 100);
                    const daysInM = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
                    pctMonth = Math.round((now.getDate() / daysInM) * 100);
                    const startY = new Date(now.getFullYear(), 0, 1);
                    const dayOfY = Math.floor((now - startY) / 86400000) + 1;
                    pctYear = Math.min(100, Math.round((dayOfY / 365) * 100));
                    yearLabel = String(now.getFullYear());
                }

                Component.onCompleted: updatePcts()
                Timer { interval: 60000; running: wTimeProg.visible; repeat: true; onTriggered: wTimeProg.updatePcts() }

                MouseArea {
                    anchors.fill: parent
                    drag.target: parent
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wTimeProg.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(desktopWin.minWidgetY, widgetsLayer.height - wTimeProg.height)
                    onReleased: {
                        wTimeProg.x = desktopWin.snap20(wTimeProg.x);
                        wTimeProg.y = Math.max(desktopWin.minWidgetY, desktopWin.snap20(wTimeProg.y));
                        Theme.widgetTimeProgX = wTimeProg.x; Theme.widgetTimeProgY = wTimeProg.y; Theme.settingsChanged();
                    }
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8
                    Repeater {
                        model: [
                            { lbl: "Hoy",         pct: wTimeProg.pctDay,   col: "#f8fafc" },
                            { lbl: "Semana",      pct: wTimeProg.pctWeek,  col: "#cbd5e1" },
                            { lbl: "Mes",         pct: wTimeProg.pctMonth, col: Theme.accentLight },
                            { lbl: wTimeProg.yearLabel, pct: wTimeProg.pctYear, col: "#a3e635" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: parent.width
                            height: 22
                            radius: 11
                            color: Qt.rgba(1, 1, 1, 0.08)
                            Rectangle {
                                width: Math.max(36, parent.width * (modelData.pct / 100.0))
                                height: parent.height
                                radius: 11
                                color: modelData.col
                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.lbl
                                    color: "#090d16"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.pct + "%"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetTimeProgScale
                    onUnpinRequested: { Theme.widgetTimeProgPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetTimeProgScale = ns; }
                }
            }

            // 16. MEDIDOR CIRCULAR CPU MATERIAL 3
            Item {
                id: wGauge
                visible: Theme.widgetGaugePinned
                x: Theme.widgetGaugeX >= 0 ? Theme.widgetGaugeX : 720
                y: Theme.widgetGaugeY >= 0 ? Theme.widgetGaugeY : 220
                width: 126
                height: 126
                scale: Theme.widgetGaugeScale
                transformOrigin: Item.TopLeft

                MouseArea {
                    anchors.fill: parent
                    drag.target: parent
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wGauge.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(desktopWin.minWidgetY, widgetsLayer.height - wGauge.height)
                    onReleased: {
                        wGauge.x = desktopWin.snap20(wGauge.x);
                        wGauge.y = Math.max(desktopWin.minWidgetY, desktopWin.snap20(wGauge.y));
                        Theme.widgetGaugeX = wGauge.x; Theme.widgetGaugeY = wGauge.y; Theme.settingsChanged();
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 34
                    rotation: 12
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.80)
                    border.width: 1
                    border.color: Theme.borderSubtle
                }

                Canvas {
                    id: gaugeCanvas
                    anchors.fill: parent
                    property real pct: Theme.cpuPct
                    onPctChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const cx = width / 2, cy = height / 2, r = 42;
                        ctx.lineWidth = 7;
                        ctx.lineCap = "round";
                        ctx.strokeStyle = "rgba(255,255,255,0.12)";
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, Math.PI * 0.75, Math.PI * 2.25);
                        ctx.stroke();
                        ctx.strokeStyle = Theme.accent;
                        ctx.beginPath();
                        const span = Math.PI * 1.5 * Math.max(0.03, Math.min(1.0, pct / 100.0));
                        ctx.arc(cx, cy, r, Math.PI * 0.75, Math.PI * 0.75 + span);
                        ctx.stroke();
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Math.round(Theme.cpuPct) + "%"
                        color: Theme.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 22
                        font.bold: true
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "CPU"
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.bold: true
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetGaugeScale
                    onUnpinRequested: { Theme.widgetGaugePinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetGaugeScale = ns; }
                }
            }

            // 17. CÁPSULA CLIMA INCLINADA MATERIAL 3
            Item {
                id: wWeatherPill
                visible: Theme.widgetWeatherPillPinned
                x: Theme.widgetWeatherPillX >= 0 ? Theme.widgetWeatherPillX : 720
                y: Theme.widgetWeatherPillY >= 0 ? Theme.widgetWeatherPillY : 96
                width: 136
                height: 82
                scale: Theme.widgetWeatherPillScale
                transformOrigin: Item.TopLeft

                MouseArea {
                    anchors.fill: parent
                    drag.target: parent
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wWeatherPill.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(desktopWin.minWidgetY, widgetsLayer.height - wWeatherPill.height)
                    onReleased: {
                        wWeatherPill.x = desktopWin.snap20(wWeatherPill.x);
                        wWeatherPill.y = Math.max(desktopWin.minWidgetY, desktopWin.snap20(wWeatherPill.y));
                        Theme.widgetWeatherPillX = wWeatherPill.x; Theme.widgetWeatherPillY = wWeatherPill.y; Theme.settingsChanged();
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 128
                    height: 68
                    radius: 34
                    rotation: -14
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.84)
                    border.width: 1
                    border.color: Theme.borderSubtle
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰖔"
                        color: Theme.accentLight
                        font.family: Theme.fontMono
                        font.pixelSize: 26
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.tempStr
                        color: Theme.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 20
                        font.bold: true
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetWeatherPillScale
                    onUnpinRequested: { Theme.widgetWeatherPillPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetWeatherPillScale = ns; }
                }
            }

            // 18. ONDAS DE AUDIO CIRCULARES (Espectro radial en vivo)
            Item {
                id: wCircleVis
                visible: Theme.widgetCircleVisPinned
                x: Theme.widgetCircleVisX >= 0 ? Theme.widgetCircleVisX : 540
                y: Theme.widgetCircleVisY >= 0 ? Theme.widgetCircleVisY : 260
                width: 196
                height: 196
                scale: Theme.widgetCircleVisScale
                transformOrigin: Item.TopLeft

                MouseArea {
                    anchors.fill: parent
                    drag.target: parent
                    drag.axis: Drag.XAndYAxis
                    drag.minimumX: 0; drag.maximumX: Math.max(0, widgetsLayer.width - wCircleVis.width)
                    drag.minimumY: desktopWin.minWidgetY; drag.maximumY: Math.max(desktopWin.minWidgetY, widgetsLayer.height - wCircleVis.height)
                    onReleased: {
                        wCircleVis.x = desktopWin.snap20(wCircleVis.x);
                        wCircleVis.y = Math.max(desktopWin.minWidgetY, desktopWin.snap20(wCircleVis.y));
                        Theme.widgetCircleVisX = wCircleVis.x; Theme.widgetCircleVisY = wCircleVis.y; Theme.settingsChanged();
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 108
                    height: 108
                    radius: 54
                    color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.72)
                    border.width: 2
                    border.color: Theme.accent
                    Text {
                        anchors.centerIn: parent
                        text: Theme.audioHasSignal ? "󰝚" : "󰎈"
                        color: Theme.accentLight
                        font.family: Theme.fontMono
                        font.pixelSize: 28
                    }
                }

                Canvas {
                    id: circleVisCanvas
                    anchors.fill: parent
                    readonly property var bands: Theme.audioBands
                    onBandsChanged: if (wCircleVis.visible) requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        const cx = width / 2, cy = height / 2;
                        const total = 48;
                        const baseR = 58;
                        const bArr = Theme.audioBands || [];
                        ctx.lineCap = "round";
                        for (let i = 0; i < total; i++) {
                            const bIdx = i % 24;
                            const val = Number(bArr[bIdx] || 0);
                            const barLen = 5 + (val / 100.0) * 34;
                            const ang = (i / total) * Math.PI * 2 - Math.PI / 2;
                            const x1 = cx + Math.cos(ang) * baseR;
                            const y1 = cy + Math.sin(ang) * baseR;
                            const x2 = cx + Math.cos(ang) * (baseR + barLen);
                            const y2 = cy + Math.sin(ang) * (baseR + barLen);
                            ctx.lineWidth = 3.2;
                            ctx.strokeStyle = val > 55 ? Theme.accentLight : Theme.accent;
                            ctx.globalAlpha = val > 2 ? 0.94 : 0.30;
                            ctx.beginPath();
                            ctx.moveTo(x1, y1);
                            ctx.lineTo(x2, y2);
                            ctx.stroke();
                        }
                        ctx.globalAlpha = 1.0;
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetCircleVisScale
                    onUnpinRequested: { Theme.widgetCircleVisPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetCircleVisScale = ns; }
                }
            }

            // 19. ÓRBITA APHELIO (Solo Logo 'A' + Espectro Orbital con cola larga + Planeta girando)
            Item {
                id: wAphelioDisc
                visible: Theme.widgetAphelioDiscPinned
                x: Theme.widgetAphelioDiscX >= 0 ? Theme.widgetAphelioDiscX : 460
                y: Theme.widgetAphelioDiscY >= 0 ? Theme.widgetAphelioDiscY : 150
                width: 260
                height: 230
                scale: Theme.widgetAphelioDiscScale
                transformOrigin: Item.TopLeft

                property real planetAngle: -0.44
                property var smoothedBins: {
                    const a = [];
                    for (let i = 0; i < 64; i++) a.push(0.0);
                    return a;
                }

                Timer {
                    interval: 30
                    running: wAphelioDisc.visible
                    repeat: true
                    onTriggered: {
                        wAphelioDisc.planetAngle += 0.022;
                        const bArr = Theme.audioBands || [];
                        const active = Theme.audioHasSignal;
                        const sb = wAphelioDisc.smoothedBins;
                        for (let i = 0; i < 64; i++) {
                            const bIdx = Math.min(23, Math.floor((i / 64) * 24));
                            const raw = active ? (Number(bArr[bIdx] || 0) / 100.0) : 0.0;
                            sb[i] = sb[i] + (raw - sb[i]) * (active ? 0.42 : 0.22);
                            if (sb[i] < 0.002) sb[i] = 0.0;
                        }
                        orbitSpecCanvas.requestPaint();
                    }
                }

                Canvas {
                    id: orbitSpecCanvas
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        const scaleF = Math.min(width / 230, height / 205);
                        const cx = width * 0.5;
                        const cy = height * 0.51;
                        const rx = 86 * scaleF;
                        const ry = 34 * scaleF;
                        const numSegments = 160;
                        const tilt = (-37 * Math.PI) / 180;
                        const cosT = Math.cos(tilt);
                        const sinT = Math.sin(tilt);
                        const now = Date.now();
                        const sb = wAphelioDisc.smoothedBins;

                        let avgEnergy = 0;
                        for (let i = 0; i < 64; i++) avgEnergy += sb[i];
                        avgEnergy /= 64;

                        function ellipsePoint(theta, radOff) {
                            const nx = Math.cos(theta) / rx;
                            const ny = Math.sin(theta) / ry;
                            const nLen = Math.hypot(nx, ny) || 1;
                            const lx = rx * Math.cos(theta) + (nx / nLen) * radOff;
                            const ly = ry * Math.sin(theta) + (ny / nLen) * radOff;
                            return {
                                x: cx + lx * cosT - ly * sinT,
                                y: cy + lx * sinT + ly * cosT
                            };
                        }

                        // Estela del espectro detrás del planeta (~205° de cola, transición suave)
                        const pts = [];
                        const maxWakeAngle = Math.PI * 1.15;
                        for (let i = 0; i <= numSegments; i++) {
                            const idx = i % numSegments;
                            const theta = (idx / numSegments) * Math.PI * 2;
                            const lag = (wAphelioDisc.planetAngle - theta + Math.PI * 2) % (Math.PI * 2);

                            let wakeEnvelope = 0;
                            if (lag < maxWakeAngle) {
                                const attachRamp = Math.min(1, lag / 0.10);
                                const normLag = lag / maxWakeAngle;
                                const decayTail = Math.pow(1 - normLag, 0.95);
                                wakeEnvelope = attachRamp * Math.max(0, decayTail);
                            }

                            const binPos = Math.min(63, Math.floor((lag / maxWakeAngle) * 63));
                            const freqVal = sb[binPos] || 0;

                            const wave1 = Math.sin(theta * 8 - now * 0.012);
                            const wave2 = Math.cos(theta * 15 + now * 0.018) * 0.72;
                            const wave3 = Math.sin(theta * 27 - now * 0.025) * 0.48;
                            const contourShape = (wave1 + wave2 + wave3) / 1.5;

                            const displacement = freqVal * 26 * scaleF * contourShape * wakeEnvelope;
                            const pt = ellipsePoint(theta, displacement);
                            pts.push({ x: pt.x, y: pt.y, theta: theta, energy: freqVal * wakeEnvelope });
                        }

                        const acc = Theme.accent;
                        const accL = Theme.accentLight;
                        const rA = Math.round(acc.r * 255), gA = Math.round(acc.g * 255), bA = Math.round(acc.b * 255);
                        const rL = Math.round(accL.r * 255), gL = Math.round(accL.g * 255), bL = Math.round(accL.b * 255);

                        function drawOrbitHalf(isFront) {
                            ctx.save();
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";
                            for (let i = 0; i < numSegments; i++) {
                                const p0 = pts[i];
                                const p1 = pts[i + 1];
                                const midTheta = (p0.theta + p1.theta) * 0.5;
                                const midSin = Math.sin(midTheta);
                                if ((isFront && midSin < 0) || (!isFront && midSin >= 0)) continue;

                                // Transición continua de profundidad (0 atrás -> 0.5 bordes -> 1 adelante)
                                const depth = (midSin + 1.0) * 0.5;
                                const e = p0.energy;
                                ctx.beginPath();
                                ctx.moveTo(p0.x, p0.y);
                                ctx.lineTo(p1.x, p1.y);

                                const t = Math.min(1.0, depth * 0.75 + e * 0.35);
                                const rCol = Math.round(rA * (1 - t) + rL * t);
                                const gCol = Math.round(gA * (1 - t) + gL * t);
                                const bCol = Math.round(bA * (1 - t) + bL * t);
                                const alpha = Math.min(1.0, (0.38 + depth * 0.46) + e * 0.24);
                                ctx.lineWidth = (1.75 + depth * 0.65 + e * 0.95) * scaleF;
                                ctx.strokeStyle = "rgba(" + rCol + ", " + gCol + ", " + bCol + ", " + alpha.toFixed(2) + ")";
                                ctx.stroke();
                            }
                            ctx.restore();
                        }

                        function drawPlanet() {
                            const pPos = ellipsePoint(wAphelioDisc.planetAngle, 0);
                            const planetR = (5.6 + avgEnergy * 2.1) * scaleF;
                            ctx.save();
                            ctx.beginPath();
                            ctx.arc(pPos.x, pPos.y, planetR, 0, Math.PI * 2);
                            ctx.fillStyle = acc;
                            ctx.fill();

                            ctx.beginPath();
                            ctx.arc(pPos.x, pPos.y, planetR * 0.46, 0, Math.PI * 2);
                            ctx.fillStyle = "#f8fafc";
                            ctx.fill();
                            ctx.restore();
                        }

                        const planetInFront = Math.sin(wAphelioDisc.planetAngle) >= 0;

                        // 1. Mitad trasera de la órbita (y planeta si está detrás de la A)
                        drawOrbitHalf(false);
                        if (!planetInFront) drawPlanet();

                        // 2. Emblema 'A' de Aphelio OS adaptado al tema
                        function mapX(vx) { return cx + (vx - 110) * scaleF; }
                        function mapY(vy) { return cy + (vy - 100) * scaleF; }

                        ctx.save();
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";

                        const aGrad = ctx.createLinearGradient(mapX(58), mapY(24), mapX(162), mapY(158));
                        aGrad.addColorStop(0, "#f8fafc");
                        aGrad.addColorStop(0.55, accL);
                        aGrad.addColorStop(1, acc);

                        ctx.beginPath();
                        ctx.moveTo(mapX(60), mapY(156));
                        ctx.lineTo(mapX(110), mapY(26));
                        ctx.lineTo(mapX(160), mapY(156));
                        ctx.lineTo(mapX(130), mapY(116));
                        ctx.strokeStyle = aGrad;
                        ctx.lineWidth = 4.6 * scaleF;
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.moveTo(mapX(60), mapY(156));
                        ctx.lineTo(mapX(106), mapY(108));
                        ctx.strokeStyle = "#f8fafc";
                        ctx.lineWidth = 4.4 * scaleF;
                        ctx.stroke();

                        // Núcleo central pulsante con bajos
                        const coreR = (5.4 + avgEnergy * 4.2) * scaleF;
                        ctx.beginPath();
                        ctx.arc(mapX(107), mapY(107), coreR, 0, Math.PI * 2);
                        ctx.fillStyle = accL;
                        ctx.fill();
                        ctx.restore();

                        // 3. Mitad delantera de la órbita (y planeta si está delante de la A)
                        drawOrbitHalf(true);
                        if (planetInFront) drawPlanet();
                    }
                }

                WidgetEditChrome {
                    currentScale: Theme.widgetAphelioDiscScale
                    onUnpinRequested: { Theme.widgetAphelioDiscPinned = false; Theme.settingsChanged(); }
                    onResized: function(ns) { Theme.widgetAphelioDiscScale = ns; }
                }
            }
            }
        }

        // BARRA SUPERIOR GRANDE DE MODO EDICIÓN (FUERA DEL ZOOM, ARRIBA DE LA VISTA PREVIA)
        Rectangle {
            visible: Theme.widgetEditMode
            z: 95
            x: 368 + Math.max(12, ((desktopWin.width - 368) - width) / 2)
            y: 56
            width: editBarRow.implicitWidth + 32
            height: 48
            radius: 24
            color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.94)
            border.width: 1.5
            border.color: Theme.accent

            Row {
                id: editBarRow
                anchors.centerIn: parent
                spacing: 14

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰏫  Editando widgets • Arrastra del panel o mueve en la cuadrícula"
                    color: Theme.textPrimary
                    font.family: Theme.fontSans
                    font.pixelSize: 12
                    font.bold: true
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: resetEdTxt.implicitWidth + 24
                    height: 34
                    radius: 17
                    color: resetEdHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1
                    border.color: Theme.borderSubtle
                    Text {
                        id: resetEdTxt
                        anchors.centerIn: parent
                        text: "󰑙  Restablecer"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                    }
                    HoverHandler { id: resetEdHov }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Theme.resetWidgetPositions();
                            Theme.settingsChanged();
                        }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: saveEdTxt.implicitWidth + 28
                    height: 34
                    radius: 17
                    color: saveEdHov.hovered ? "#6ee7b7" : "#34d399"
                    Text {
                        id: saveEdTxt
                        anchors.centerIn: parent
                        text: "󰄬  Actualizar y Guardar"
                        color: "#090d16"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                    }
                    HoverHandler { id: saveEdHov }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Theme.widgetEditMode = false;
                            Theme.leftDrawerOpen = false;
                            Theme.settingsChanged();
                        }
                    }
                }
            }
        }

        // FANTASMA FLOTANTE AL ARRASTRAR UN WIDGET DESDE EL PANEL IZQUIERDO
        Rectangle {
            visible: Theme.draggingWidgetId !== ""
            x: Theme.draggingWidgetX - width / 2
            y: Theme.draggingWidgetY - height / 2
            width: 148
            height: 40
            radius: 20
            z: 99
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.92)
            border.width: 1.5
            border.color: "#ffffff"
            Text {
                anchors.centerIn: parent
                text: "󰐃  Soltar: " + Theme.draggingWidgetId
                color: "#090d16"
                font.family: Theme.fontSans
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    // 2. Menú contextual nativo Quickshell (Overlay) con cristal Material-Glass
    PanelWindow {
        id: ctxWin

        visible: ctxCard.opacity > 0.01 || Theme.ctxMenuOpen

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Theme.ctxMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        WlrLayershell.namespace: "aphelio-context-menu"

        onVisibleChanged: {
            if (visible) ctxRoot.forceActiveFocus();
        }

        function triggerItem(id) {
            if (id === "term") {
                Theme.ctxMenuOpen = false;
                Quickshell.execDetached(["kitty"]);
            } else if (id === "files") {
                Theme.ctxMenuOpen = false;
                Quickshell.execDetached(["env", "-u", "QT_WAYLAND_DISABLE_WINDOWDECORATION", "QT_QPA_PLATFORMTHEME=kde", "QT_STYLE_OVERRIDE=Breeze", "dolphin"]);
            } else if (id === "browser") {
                Theme.ctxMenuOpen = false;
                Quickshell.execDetached(["zen-browser"]);
            } else if (id === "wallpaper") {
                Theme.closePopovers();
                Theme.hubInitialTab = "wallpapers";
                Theme.hubOpen = true;
            } else if (id === "carousel") {
                Theme.closePopovers();
                Theme.carouselOpen = true;
            } else if (id === "cc") {
                Theme.closePopovers();
                Theme.ccOpen = true;
            } else if (id === "settings") {
                Theme.closePopovers();
                Theme.settingsOpen = true;
            } else if (id === "launcher") {
                Theme.closePopovers();
                Theme.launcherOpen = true;
            } else if (id === "snip") {
                Theme.ctxMenuOpen = false;
                Quickshell.execDetached(["bash", "-c", "sleep 0.28 && mkdir -p \"$HOME/Imágenes/Capturas\" && FILE=\"$HOME/Imágenes/Capturas/aphelio-$(date +%Y%m%d-%H%M%S).png\" && GEOM=\"$(slurp)\" && [ -n \"$GEOM\" ] && grim -g \"$GEOM\" \"$FILE\" && (wl-copy < \"$FILE\" 2>/dev/null || true) && notify-send -a 'Aphelio Captura' 'Captura guardada' \"$(basename \"$FILE\") copiada al portapapeles\""]);
            } else if (id === "lock") {
                Theme.closePopovers();
                Theme.locked = true;
            }
        }

        Item {
            id: ctxRoot
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Theme.ctxMenuOpen = false

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: function(mouse) {
                    if (mouse.button === Qt.LeftButton) {
                        Theme.ctxMenuOpen = false;
                    } else if (mouse.button === Qt.RightButton) {
                        Theme.ctxMenuX = mouse.x;
                        Theme.ctxMenuY = mouse.y;
                    }
                }
            }

            Rectangle {
                id: ctxCard
                width: 238
                height: ctxCol.implicitHeight + 16
                radius: 20
                border.width: 1
                border.color: Theme.borderSubtle
                transformOrigin: Item.TopLeft

                x: ctxRoot.width > 0 ? Math.max(12, Math.min(ctxRoot.width - width - 12, Theme.ctxMenuX)) : Theme.ctxMenuX
                y: ctxRoot.height > 0 ? Math.max(54, Math.min(ctxRoot.height - height - 16, Theme.ctxMenuY)) : Theme.ctxMenuY

                opacity: Theme.ctxMenuOpen ? 1.0 : 0.0
                scale: Theme.ctxMenuOpen ? 1.0 : 0.93

                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.panelTop }
                    GradientStop { position: 1.0; color: Theme.panelBottom }
                }

                Behavior on opacity {
                    NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 1
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: 1
                    color: Theme.specularLine
                }

                // Evita que el MouseArea de fondo cierre al hacer clic dentro del menú
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                }

                Column {
                    id: ctxCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 3

                    Repeater {
                        model: [
                            { id: "term",      icon: "󰆍", label: "Terminal",          sub: "Kitty", sep: false },
                            { id: "files",     icon: "󰉋", label: "Archivos",          sub: "Dolphin", sep: false },
                            { id: "browser",   icon: "󰖟", label: "Navegador",         sub: "Zen", sep: false },
                            { id: "sep1",      icon: "",  label: "",                  sub: "", sep: true },
                            { id: "wallpaper", icon: "󰸉", label: "Cambiar Fondo",      sub: "", sep: false },
                            { id: "carousel",  icon: "󰋩", label: "Carrusel de Fondos", sub: "", sep: false },
                            { id: "cc",        icon: "󰕮", label: "Centro de Control",  sub: "", sep: false },
                            { id: "settings",  icon: "󰒓", label: "Ajustes Aphelio",   sub: "", sep: false },
                            { id: "launcher",  icon: "󰀻", label: "Aplicaciones",      sub: "", sep: false },
                            { id: "sep2",      icon: "",  label: "",                  sub: "", sep: true },
                            { id: "snip",      icon: "󰆞", label: "Captura de Área",   sub: "", sep: false },
                            { id: "lock",      icon: "󰌾", label: "Bloquear Pantalla", sub: "", sep: false }
                        ]

                        delegate: Item {
                            required property var modelData
                            width: ctxCol.width
                            height: modelData.sep ? 7 : 33

                            Rectangle {
                                visible: modelData.sep
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                height: 1
                                color: Theme.borderSubtle
                            }

                            Rectangle {
                                visible: !modelData.sep
                                anchors.fill: parent
                                radius: 12
                                color: itemHov.hovered ? Theme.accent : "transparent"

                                Behavior on color {
                                    ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 10

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        color: itemHov.hovered ? "#090d16" : Theme.accent
                                        font.family: Theme.fontMono
                                        font.pixelSize: 15
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: itemHov.hovered ? "#090d16" : Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        font.weight: itemHov.hovered ? Font.DemiBold : Font.Medium
                                    }
                                }

                                Text {
                                    visible: modelData.sub.length > 0
                                    anchors.right: parent.right
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.sub
                                    color: itemHov.hovered ? "#090d16" : Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }

                                HoverHandler { id: itemHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ctxWin.triggerItem(modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 3. Backdrop difuminado para la vista general (Overview) de Niri
    PanelWindow {
        id: niriOverviewBackdrop
        visible: Theme.activeCompositor === "niri" && !Theme.locked && !desktopWin.isVideo
        anchors { top: true; bottom: true; left: true; right: true }
        color: "#05070e"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "aphelio-overview-backdrop"

        Image {
            id: ovWpImg
            anchors.fill: parent
            source: Theme.currentWallpaper && !desktopWin.isVideo ? ("file://" + Theme.currentWallpaper) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }

        MultiEffect {
            anchors.fill: parent
            source: ovWpImg
            blurEnabled: true
            blur: 0.72
            blurMax: 48
            saturation: -0.08
            visible: ovWpImg.status === Image.Ready
        }

        Rectangle {
            anchors.fill: parent
            color: "#050811"
            opacity: 0.46
        }
    }
}

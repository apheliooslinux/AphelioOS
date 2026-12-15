import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

PanelWindow {
    id: hubWin

    visible: hubPanel.opacity > 0.01 || Theme.hubOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: Theme.folderPickerActive ? WlrLayer.Bottom : WlrLayer.Overlay
    WlrLayershell.namespace: "aphelio-central-hub"
    WlrLayershell.keyboardFocus: (hubWin.schemeModalOpen && !Theme.folderPickerActive) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string currentTab: "dashboard"
    property int waveTick: 0
    property int playerIndex: 0
    property string mediaSubTab: "lyrics"
    property string eqPreset: "balanced"
    property bool eqEnabled: true
    property var eqGains: [2, 3, 1, 0, 2, 4, 5]
    readonly property var eqPresetsMap: ({
        "flat":     [0, 0, 0, 0, 0, 0, 0],
        "balanced": [2, 3, 1, 0, 2, 4, 5],
        "bass":     [8, 7, 3, 0, -1, 1, 2],
        "vocal":    [-2, -1, 2, 5, 6, 4, 1],
        "club":     [5, 4, 2, 1, 3, 5, 4],
        "rock":     [5, 3, -1, -2, 2, 5, 6],
        "soft":     [2, 1, 0, 1, 0, -2, -3]
    })
    function applyEqGains() {
        if (!eqEnabled) {
            Quickshell.execDetached(["/usr/local/bin/aphelio-eq", "off"]);
            return;
        }
        const g = eqGains;
        Quickshell.execDetached(["/usr/local/bin/aphelio-eq", String(g[0]), String(g[1]), String(g[2]), String(g[3]), String(g[4]), String(g[5]), String(g[6])]);
    }
    function selectEqPreset(id) {
        eqPreset = id;
        if (eqPresetsMap[id]) {
            eqGains = eqPresetsMap[id].slice();
        }
        applyEqGains();
    }
    property bool folderDropdownOpen: false
    property bool schemeModalOpen: false
    property string schemeSearch: ""
    readonly property var colorSchemes: [
        { id: "content",     label: "M3 Contenido" },
        { id: "tonal-spot",  label: "M3 Punto tonal" },
        { id: "fruit-salad", label: "M3 Ensalada de frutas" },
        { id: "rainbow",     label: "M3 Arcoíris" },
        { id: "monochrome",  label: "M3 Monocromo" },
        { id: "obsidian",    label: "M3 Obsidiana" },
        { id: "vibrant",     label: "Vibrante" },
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
    property string clockHour: "12"
    property string clockMin: "00"
    property int currentDay: 1
    property string monthLabel: "Noviembre 2026"
    property var calendarCells: []

    readonly property var player: (Mpris.players.values.length > 0)
        ? Mpris.players.values[playerIndex % Mpris.players.values.length]
        : null
    readonly property string trackTitle: player && player.trackTitle ? player.trackTitle : "Sin reproducción"
    readonly property string trackArtist: player && (player.trackArtist || player.identity) ? (player.trackArtist || player.identity) : "Ningún reproductor activo"
    readonly property bool isPlaying: player ? player.isPlaying : false
    readonly property real trackPos: (player && player.positionSupported && player.position > 0) ? player.position : 0
    readonly property real trackLen: (player && player.lengthSupported && player.length > 0) ? player.length : 0

    property var syncedLyrics: []
    property string plainLyrics: ""
    property string lyricsLastKey: ""
    property bool lyricsLoading: false
    readonly property int activeLyricIdx: {
        if (!syncedLyrics || syncedLyrics.length === 0) return -1;
        let idx = 0;
        for (let i = 0; i < syncedLyrics.length; i++) {
            if (syncedLyrics[i].t <= trackPos + 0.4) idx = i;
            else break;
        }
        return idx;
    }

    onTrackTitleChanged: fetchLyricsIfNeeded()
    onTrackArtistChanged: fetchLyricsIfNeeded()
    function fetchLyricsIfNeeded() {
        const key = (trackTitle || "") + "||" + (trackArtist || "");
        if (key === lyricsLastKey) return;
        lyricsLastKey = key;
        syncedLyrics = [];
        plainLyrics = "";
        if (!player || !trackTitle || trackTitle === "Sin reproducción") return;
        lyricsLoading = true;
        lyricsProc.running = false;
        lyricsProc.command = ["/usr/local/bin/aphelio-lyrics", trackTitle, trackArtist];
        lyricsProc.running = true;
    }

    Process {
        id: lyricsProc
        stdout: StdioCollector {
            onStreamFinished: {
                hubWin.lyricsLoading = false;
                try {
                    const obj = JSON.parse(text.trim() || "{}");
                    hubWin.syncedLyrics = Array.isArray(obj.synced) ? obj.synced : [];
                    hubWin.plainLyrics = obj.plain || "";
                } catch (e) {
                    hubWin.syncedLyrics = [];
                    hubWin.plainLyrics = "";
                }
            }
        }
    }

    function formatTime(secs) {
        const s = Math.max(0, Math.floor(Number(secs) || 0));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return String(m).padStart(2, "0") + ":" + String(r).padStart(2, "0");
    }

    function shortFolderLabel(dirPath) {
        const s = String(dirPath || "/usr/share/aphelio/assets/wallpapers");
        if (s === "/usr/share/aphelio/assets/wallpapers") return "Aphelio Wallpapers";
        const m = s.match(/^\/home\/[^/]+(.*)$/);
        if (m) return "~" + (m[1] || "");
        return s;
    }

    Connections {
        target: Theme
        function onHubOpenChanged() {
            if (Theme.hubOpen) {
                hubWin.currentTab = Theme.hubInitialTab || "dashboard";
                hubWin.folderDropdownOpen = false;
            } else {
                Theme.hubInitialTab = "dashboard";
                hubWin.folderDropdownOpen = false;
            }
        }
    }

    function refreshCalendar() {
        const now = new Date();
        clockHour = String(now.getHours()).padStart(2, "0");
        clockMin = String(now.getMinutes()).padStart(2, "0");
        currentDay = now.getDate();
        const months = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
        monthLabel = months[now.getMonth()] + " " + now.getFullYear();

        const first = new Date(now.getFullYear(), now.getMonth(), 1);
        const startOffset = (first.getDay() + 6) % 7;
        const daysInMonth = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
        const arr = [];
        for (let i = 0; i < startOffset; i++) arr.push(0);
        for (let d = 1; d <= daysInMonth; d++) arr.push(d);
        calendarCells = arr;
    }

    Component.onCompleted: {
        refreshCalendar();
        if (Theme.hubOpen) {
            hubWin.currentTab = Theme.hubInitialTab || "dashboard";
        }
    }

    Timer {
        interval: 2000
        running: Theme.hubOpen
        repeat: true
        onTriggered: hubWin.refreshCalendar()
    }

    Timer {
        interval: 130
        running: hubWin.isPlaying && Theme.hubOpen && hubWin.currentTab === "media"
        repeat: true
        onTriggered: hubWin.waveTick = (hubWin.waveTick + 1) % 12
    }

    // Clic fuera del Hub cierra el panel
    MouseArea {
        anchors.fill: parent
        onClicked: Theme.closePopovers()
    }

    Rectangle {
        id: hubPanel
        readonly property bool isBottomMode: Theme.barPosition === "bottom"
        readonly property bool isWinSolid: Theme.layoutProfile === "windows"
        anchors.top: isBottomMode ? undefined : parent.top
        anchors.bottom: isBottomMode ? parent.bottom : undefined
        anchors.right: (isBottomMode && isWinSolid) ? parent.right : undefined
        anchors.horizontalCenter: (isBottomMode && isWinSolid) ? undefined : parent.horizontalCenter
        anchors.topMargin: 56
        anchors.bottomMargin: Theme.barHeight + 10
        anchors.rightMargin: 12
        width: isWinSolid ? 304 : 780
        height: isWinSolid ? 338 : 496
        radius: isWinSolid ? 16 : 28
        color: isWinSolid ? Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.03), Math.min(1, Theme.surfaceBase.g + 0.03), Math.min(1, Theme.surfaceBase.b + 0.04), 0.98) : "transparent"
        border.width: 1
        border.color: Theme.borderSubtle
        opacity: Theme.hubOpen ? 1.0 : 0.0
        scale: Theme.hubOpen ? 1.0 : 0.95
        transform: Translate {
            y: Theme.hubOpen ? 0 : (hubPanel.isBottomMode ? 24 : -20)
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
            visible: !hubPanel.isWinSolid
            anchors.fill: parent
            panelX: hubPanel.x
            panelY: hubPanel.y
            screenW: hubWin.width
            screenH: hubWin.height
            cornerRadius: 30
        }

        MouseArea {
            anchors.fill: parent
        }

        // Modo Windows Minimalista: solo Calendario limpio
        Column {
            visible: hubPanel.isWinSolid
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            Item {
                width: parent.width
                height: 28
                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: hubWin.monthLabel
                    color: Theme.textPrimary
                    font.family: Theme.fontSans
                    font.pixelSize: 15
                    font.bold: true
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 22
                    width: winHoyTxt.implicitWidth + 14
                    radius: 11
                    color: Theme.accentSoft
                    Text {
                        id: winHoyTxt
                        anchors.centerIn: parent
                        text: "Hoy " + hubWin.currentDay
                        color: Theme.accent
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.borderSubtle }

            Grid {
                columns: 7
                columnSpacing: 6
                rowSpacing: 8
                anchors.horizontalCenter: parent.horizontalCenter

                Repeater {
                    model: ["L", "M", "X", "J", "V", "S", "D"]
                    delegate: Text {
                        required property string modelData
                        width: 32
                        height: 20
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                    }
                }

                Repeater {
                    model: hubWin.calendarCells
                    delegate: Rectangle {
                        required property int modelData
                        readonly property bool isToday: modelData === hubWin.currentDay
                        width: 32
                        height: 32
                        radius: 16
                        color: isToday ? Theme.accent : (wDayH.hovered && modelData > 0 ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                        HoverHandler { id: wDayH }
                        Text {
                            anchors.centerIn: parent
                            text: modelData > 0 ? String(modelData) : ""
                            color: isToday ? "#090d16" : Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.bold: isToday
                        }
                    }
                }
            }
        }

        Column {
            visible: !hubPanel.isWinSolid
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // BARRA SUPERIOR PRO: Estado + Tabs segmentados + Acciones rápidas
            Item {
                width: parent.width
                height: 38

                // Izquierda: Logo + Nombre
                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Rectangle {
                        width: 30; height: 30; radius: 15
                        color: Qt.rgba(56 / 255, 189 / 255, 248 / 255, 0.14)
                        border.width: 1; border.color: Theme.accent
                        IconImage {
                            anchors.centerIn: parent
                            source: "file:///usr/share/aphelio/assets/aphelio-icon-256.png"
                            implicitSize: 18; mipmap: true
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "AphelioOS"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                    }
                }

                Rectangle {
                    id: segBar
                    anchors.centerIn: parent
                    height: 36
                    width: tabRow.implicitWidth + 8
                    radius: 18
                    color: Qt.rgba(0, 0, 0, 0.34)
                    border.width: 1
                    border.color: Theme.borderSubtle

                    property real targetX: 4
                    property real targetW: 94

                    function syncTo(nx, nw) {
                        if (nw > 0) {
                            targetX = nx;
                            targetW = nw;
                        }
                    }

                    Rectangle {
                        y: 4
                        height: 28
                        radius: 14
                        color: "#f7f2e6"
                        x: segBar.targetX
                        width: segBar.targetW

                        Behavior on x {
                            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                        }
                        Behavior on width {
                            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                        }
                    }

                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            id: tabRep
                            model: [
                                { id: "dashboard",   ico: "󰕮", label: "Dashboard" },
                                { id: "media",       ico: "󰎈", label: "Media" },
                                { id: "performance", ico: "󰓅", label: "Performance" },
                                { id: "wallpapers",  ico: "󰸉", label: "Wallpapers" }
                            ]
                            delegate: Item {
                                required property var modelData
                                readonly property bool act: hubWin.currentTab === modelData.id
                                height: 28
                                width: tRowInner.implicitWidth + 24

                                onActChanged: if (act) segBar.syncTo(tabRow.x + x, width)
                                onXChanged: if (act) segBar.syncTo(tabRow.x + x, width)
                                onWidthChanged: if (act) segBar.syncTo(tabRow.x + x, width)
                                Component.onCompleted: if (act) segBar.syncTo(tabRow.x + x, width)

                                Row {
                                    id: tRowInner
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.ico
                                        color: act ? "#090d16" : (tHov.hovered ? Theme.textPrimary : Theme.textSecondary)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: act ? "#090d16" : (tHov.hovered ? Theme.textPrimary : Theme.textSecondary)
                                        font.family: Theme.fontSans
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                }
                                HoverHandler { id: tHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hubWin.currentTab = modelData.id;
                                        hubWin.folderDropdownOpen = false;
                                    }
                                }
                            }
                        }
                    }
                }

                // Derecha: Chip de usuario (Ajustes) + Bloquear + Energía
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        height: 32
                        width: usrChipRow.implicitWidth + 16
                        radius: 16
                        color: usrChipH.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Theme.borderSubtle
                        HoverHandler { id: usrChipH }
                        Row {
                            id: usrChipRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20; height: 20; radius: 10
                                color: Theme.accentSoft
                                border.width: 1; border.color: Theme.accent
                                IconImage {
                                    anchors.centerIn: parent
                                    source: "file:///usr/share/aphelio/assets/aphelio-icon-256.png"
                                    implicitSize: 13; mipmap: true
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "aphelio"
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Theme.closePopovers();
                                Theme.settingsOpen = true;
                            }
                        }
                    }

                    Repeater {
                        model: [
                            { ico: "󰌾", tip: "Bloquear", act: "lock", danger: false },
                            { ico: "󰐥", tip: "Energía", act: "power", danger: true }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: 32
                            height: 32
                            radius: 16
                            color: qaHov.hovered ? (modelData.danger ? Qt.rgba(244/255, 63/255, 94/255, 0.25) : Qt.rgba(1, 1, 1, 0.12)) : Qt.rgba(1, 1, 1, 0.05)
                            border.width: 1
                            border.color: Theme.borderSubtle
                            Text {
                                anchors.centerIn: parent
                                text: modelData.ico
                                color: modelData.danger && qaHov.hovered ? "#fb7185" : Theme.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 14
                            }
                            HoverHandler { id: qaHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Theme.closePopovers();
                                    if (modelData.act === "lock") {
                                        Theme.lockOpen = true;
                                    } else {
                                        Theme.ccOpen = true;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.borderSubtle
            }

            // TAB 1: DASHBOARD (Diseño 3 — Hero Panorámico + Tira Bento de 3 Tarjetas)
            Column {
                visible: hubWin.currentTab === "dashboard"
                width: parent.width
                height: parent.height - 68
                spacing: 12

                // 1. TARJETA HERO PANORÁMICA: Reloj & Clima (Izquierda) + 3 Anillos Telemetría (Derecha)
                Rectangle {
                    width: parent.width
                    height: 172
                    radius: 24
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.borderSubtle
                    clip: true

                    // Aura atmosférica sutil detrás del reloj
                    Rectangle {
                        width: 320; height: 220; radius: 160
                        x: 40; y: -20
                        opacity: 0.16
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.accent }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 20

                        // Mitad izquierda: Reloj grande + Fecha + Clima
                        Column {
                            width: parent.width * 0.44
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Text {
                                text: hubWin.clockHour + ":" + hubWin.clockMin
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 48
                                font.weight: Font.Medium
                            }

                            Text {
                                text: hubWin.monthLabel + " · Día " + hubWin.currentDay
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 13
                            }

                            Rectangle {
                                height: 26
                                width: thermRow.implicitWidth + 20
                                radius: 13
                                color: Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.10)

                                Row {
                                    id: thermRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { text: "󰔏"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    Text { text: Theme.tempStr + " · Sistema Térmico"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                            }
                        }

                        // Divisor vertical sutil
                        Rectangle {
                            width: 1
                            height: parent.height - 16
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.borderSubtle
                        }

                        // Mitad derecha: 3 Anillos Circulares CPU / RAM / GPU + Ver detalle ->
                        Item {
                            width: parent.width * 0.56 - 41
                            height: parent.height

                            Row {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -8
                                spacing: 20

                                Repeater {
                                    model: [
                                        { label: "CPU", val: Theme.cpuPct, col: "#38bdf8" },
                                        { label: "RAM", val: Theme.ramPct, col: "#a855f7" },
                                        { label: "GPU", val: Theme.gpuPct, col: "#34d399" }
                                    ]
                                    delegate: Column {
                                        required property var modelData
                                        readonly property real pct: Math.max(0, Math.min(100, Number(modelData.val) || 0))
                                        spacing: 6

                                        Item {
                                            width: 82
                                            height: 82

                                            Canvas {
                                                id: ringCanvas
                                                anchors.fill: parent
                                                property real animPct: pct
                                                Behavior on animPct { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                                onAnimPctChanged: requestPaint()
                                                onVisibleChanged: if (visible) requestPaint()
                                                Component.onCompleted: requestPaint()
                                                onPaint: {
                                                    const ctx = getContext("2d");
                                                    ctx.clearRect(0, 0, width, height);
                                                    const cx = width / 2, cy = height / 2, r = 34;
                                                    ctx.lineWidth = 7;
                                                    ctx.lineCap = "round";
                                                    ctx.beginPath();
                                                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                                    ctx.strokeStyle = "rgba(255,255,255,0.09)";
                                                    ctx.stroke();

                                                    const sweep = Math.max(0.08, (animPct / 100.0) * Math.PI * 2);
                                                    ctx.beginPath();
                                                    ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + sweep);
                                                    ctx.strokeStyle = modelData.col;
                                                    ctx.stroke();
                                                }
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                text: Math.round(pct) + "%"
                                                color: Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 16
                                                font.bold: true
                                            }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.label
                                            color: Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }
                                }
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                text: "Ver detalle →"
                                color: Theme.accent
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.bold: true
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hubWin.currentTab = "performance"
                                }
                            }
                        }
                    }
                }

                // 2. TIRA INFERIOR DE 3 TARJETAS SIMÉTRICAS
                Row {
                    width: parent.width
                    height: parent.height - 184
                    spacing: 12

                    // TARJETA 1: Calendario Compacto
                    Rectangle {
                        width: 248
                        height: parent.height
                        radius: 22
                        color: Theme.cardBg
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Column {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            Item {
                                width: parent.width
                                height: 22
                                Text {
                                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                    text: hubWin.monthLabel
                                    color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true
                                }
                                Rectangle {
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    height: 20; width: hoyTxt.implicitWidth + 14; radius: 10
                                    color: Qt.rgba(56/255, 189/255, 248/255, 0.14)
                                    border.width: 1; border.color: Qt.rgba(56/255, 189/255, 248/255, 0.35)
                                    Text { id: hoyTxt; anchors.centerIn: parent; text: "Hoy " + hubWin.currentDay; color: Theme.accent; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                }
                            }

                            Grid {
                                columns: 7
                                columnSpacing: 4
                                rowSpacing: 3
                                anchors.horizontalCenter: parent.horizontalCenter

                                Repeater {
                                    model: ["L", "M", "X", "J", "V", "S", "D"]
                                    delegate: Text {
                                        required property string modelData
                                        width: 27; height: 18
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        text: modelData; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                    }
                                }

                                Repeater {
                                    model: hubWin.calendarCells
                                    delegate: Rectangle {
                                        required property int modelData
                                        readonly property bool isToday: modelData === hubWin.currentDay
                                        width: 27; height: 22; radius: 11
                                        color: isToday ? Theme.accentSoft : (dayHov.hovered && modelData > 0 ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                        border.width: isToday ? 1.5 : 0
                                        border.color: isToday ? Theme.accent : "transparent"
                                        HoverHandler { id: dayHov }
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData > 0 ? String(modelData) : ""
                                            color: isToday ? Theme.textPrimary : Theme.textSecondary
                                            font.family: Theme.fontMono; font.pixelSize: 11; font.bold: isToday
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TARJETA 2: Reproductor Media + Sliders Volumen & Brillo
                    Rectangle {
                        width: parent.width - 520
                        height: parent.height
                        radius: 22
                        color: Theme.cardBg
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Column {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 12

                            Row {
                                width: parent.width
                                spacing: 12

                                Rectangle {
                                    width: 56; height: 56; radius: 14
                                    color: Qt.rgba(1, 1, 1, 0.06)
                                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.10)
                                    Text { anchors.centerIn: parent; text: "󰎈"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 24 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hubWin.currentTab = "media" }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 68
                                    spacing: 6

                                    Text {
                                        width: parent.width
                                        text: hubWin.trackTitle
                                        color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight
                                    }

                                    Row {
                                        spacing: 16
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "󰒮"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 16
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: { if (hubWin.player && hubWin.player.canGoPrevious) hubWin.player.previous(); else Quickshell.execDetached(["playerctl", "previous"]); }
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: hubWin.isPlaying ? "󰏤" : "󰐊"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 20
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: { if (hubWin.player && hubWin.player.canTogglePlaying) hubWin.player.togglePlaying(); else Quickshell.execDetached(["playerctl", "play-pause"]); }
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "󰒭"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 16
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: { if (hubWin.player && hubWin.player.canGoNext) hubWin.player.next(); else Quickshell.execDetached(["playerctl", "next"]); }
                                            }
                                        }
                                    }
                                }
                            }

                            // Slider rápido de Volumen
                            PillSlider {
                                width: parent.width
                                height: 34
                                iconGlyph: Theme.muted ? "󰖁" : "󰕾"
                                minValue: 0
                                maxValue: 100
                                value: Theme.volumePct
                                onMoved: function(nv) {
                                    Theme.volumePct = nv;
                                    if (nv > 0 && Theme.muted) Theme.muted = false;
                                    Quickshell.execDetached(["bash", "-c", "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 2>/dev/null; wpctl set-volume @DEFAULT_AUDIO_SINK@ " + nv + "% 2>/dev/null || true"]);
                                }
                            }

                            // Slider rápido de Brillo
                            PillSlider {
                                width: parent.width
                                height: 34
                                iconGlyph: "󰃠"
                                minValue: 15
                                maxValue: 100
                                value: Theme.brightnessPct
                                onMoved: function(nv) {
                                    Theme.brightnessPct = nv;
                                    if (Theme.hasBacklight) Quickshell.execDetached(["brightnessctl", "-c", "backlight", "set", nv + "%"]);
                                }
                            }
                        }
                    }

                    // TARJETA 3: Accesos Rápidos 2x2 + Estado de Sistema
                    Rectangle {
                        width: 248
                        height: parent.height
                        radius: 22
                        color: Theme.cardBg
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Column {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 10

                            Grid {
                                width: parent.width
                                columns: 2
                                columnSpacing: 8
                                rowSpacing: 8

                                Repeater {
                                    model: [
                                        { id: "cc",     ico: "󰒓", label: "Centro Control", danger: false },
                                        { id: "shot",   ico: "󰹑", label: "Captura",        danger: false },
                                        { id: "lock",   ico: "󰌾", label: "Bloquear",       danger: false },
                                        { id: "power",  ico: "󰐥", label: "Apagar",         danger: true  }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: (parent.width - 8) / 2
                                        height: 54
                                        radius: 13
                                        color: modelData.danger
                                            ? (qTileH.hovered ? Qt.rgba(244/255, 63/255, 94/255, 0.24) : Qt.rgba(244/255, 63/255, 94/255, 0.11))
                                            : (qTileH.hovered ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.05))
                                        border.width: 1
                                        border.color: modelData.danger ? Qt.rgba(244/255, 63/255, 94/255, 0.30) : Qt.rgba(1, 1, 1, 0.08)
                                        HoverHandler { id: qTileH }

                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: modelData.ico
                                                color: modelData.danger ? "#fb7185" : Theme.textPrimary
                                                font.family: Theme.fontMono; font.pixelSize: 16
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: modelData.label
                                                color: modelData.danger ? "#fda4af" : Theme.textSecondary
                                                font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.closePopovers();
                                                if (modelData.id === "cc") {
                                                    Theme.ccOpen = true;
                                                } else if (modelData.id === "shot") {
                                                    Quickshell.execDetached(["bash", "-c", "sleep 0.25 && mkdir -p \"$HOME/Imágenes/Capturas\" && FILE=\"$HOME/Imágenes/Capturas/aphelio-$(date +%Y%m%d-%H%M%S).png\" && grim \"$FILE\" && (wl-copy < \"$FILE\" 2>/dev/null || true) && notify-send -a 'Aphelio Captura' 'Captura guardada' \"$(basename \"$FILE\")\""]);
                                                } else if (modelData.id === "lock") {
                                                    Theme.lockOpen = true;
                                                } else {
                                                    Quickshell.execDetached(["systemctl", "poweroff"]);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Pill inferior de estado del sistema
                            Rectangle {
                                width: parent.width
                                height: 30
                                radius: 15
                                color: Qt.rgba(1, 1, 1, 0.04)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.07)

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 7; height: 7; radius: 3.5
                                        color: Theme.pendingUpdates > 0 ? "#fbbf24" : "#34d399"
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Wayland · " + (Theme.pendingUpdates > 0 ? Theme.pendingUpdates + " act." : "Al día")
                                        color: Theme.textSecondary
                                        font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // TAB 2: MEDIA (Fuente MPRIS2 + Vinilo + Letra/EQ + Progreso + Controles)
            Row {
                visible: hubWin.currentTab === "media"
                width: parent.width
                height: parent.height - 68
                spacing: 16

                // Tarjeta Izquierda: Fuente + Vinilo giratorio + Ecualizador en vivo
                Rectangle {
                    width: 248
                    height: parent.height
                    radius: 22
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.borderSubtle

                    // Encabezado Fuente MPRIS2
                    Item {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 14
                        height: 26

                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(132, srcTxt.implicitWidth + 18)
                            height: 24
                            radius: 12
                            color: Qt.rgba(52 / 255, 211 / 255, 153 / 255, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(52 / 255, 211 / 255, 153 / 255, 0.35)

                            Text {
                                id: srcTxt
                                anchors.centerIn: parent
                                width: parent.width - 12
                                horizontalAlignment: Text.AlignHCenter
                                text: hubWin.player ? (hubWin.player.identity || "MPRIS2") : "Aphelio Media"
                                color: "#34d399"
                                font.family: Theme.fontSans
                                font.pixelSize: 10
                                font.bold: true
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Fuente ↻"
                            color: fntHov.hovered ? Theme.accentLight : Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            font.bold: true

                            HoverHandler { id: fntHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const n = Mpris.players.values.length;
                                    if (n > 1) {
                                        hubWin.playerIndex = (hubWin.playerIndex + 1) % n;
                                        Theme.notify("Media", "Fuente cambiada", hubWin.player ? (hubWin.player.identity || "Reproductor") : "MPRIS2");
                                    } else if (n === 1) {
                                        Theme.notify("Media", "Fuente activa", hubWin.player.identity || "MPRIS2");
                                    } else {
                                        Theme.notify("Media", "Sin reproductores", "Abre Spotify, VLC o Zen Browser para reproducir.");
                                    }
                                }
                            }
                        }
                    }

                    // Halo festonado Material You (gira suavemente al reproducir)
                    Canvas {
                        id: scallopHalo
                        anchors.centerIn: vinylDisc
                        width: 166
                        height: 166
                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: 14000
                            loops: Animation.Infinite
                            running: hubWin.isPlaying && Theme.hubOpen && hubWin.currentTab === "media"
                        }
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const cx = width / 2, cy = height / 2;
                            const lobes = 12;
                            const baseR = 72;
                            const amp = 6.5;
                            ctx.beginPath();
                            const steps = 120;
                            for (let i = 0; i <= steps; i++) {
                                const a = (i / steps) * Math.PI * 2;
                                const r = baseR + Math.sin(a * lobes) * amp;
                                const px = cx + Math.cos(a) * r;
                                const py = cy + Math.sin(a) * r;
                                if (i === 0) ctx.moveTo(px, py);
                                else ctx.lineTo(px, py);
                            }
                            ctx.closePath();
                            const grad = ctx.createRadialGradient(cx, cy, 42, cx, cy, 80);
                            grad.addColorStop(0.0, "rgba(168, 85, 247, 0.36)");
                            grad.addColorStop(0.75, "rgba(56, 189, 248, 0.24)");
                            grad.addColorStop(1.0, "rgba(168, 85, 247, 0.08)");
                            ctx.fillStyle = grad;
                            ctx.fill();
                            ctx.lineWidth = 1.6;
                            ctx.strokeStyle = "rgba(192, 132, 252, 0.55)";
                            ctx.stroke();
                        }
                    }

                    // Espectro de audio circular EN EL DISCO (FFT real altos y bajos)
                    Canvas {
                        id: discSpectrumCanvas
                        anchors.centerIn: vinylDisc
                        width: 220
                        height: 220
                        readonly property var bands: Theme.audioBands
                        onBandsChanged: if (hubWin.visible && hubWin.currentTab === "media") requestPaint()
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            const cx = width / 2, cy = height / 2;
                            const total = 48;
                            const baseR = 80;
                            const bArr = Theme.audioBands || [];
                            ctx.lineCap = "round";
                            for (let i = 0; i < total; i++) {
                                const bIdx = Math.floor((i % 24));
                                const val = Number(bArr[bIdx] || 0);
                                const barLen = 4 + (val / 100.0) * 26;
                                const ang = (i / total) * Math.PI * 2 - Math.PI / 2;
                                const x1 = cx + Math.cos(ang) * baseR;
                                const y1 = cy + Math.sin(ang) * baseR;
                                const x2 = cx + Math.cos(ang) * (baseR + barLen);
                                const y2 = cy + Math.sin(ang) * (baseR + barLen);
                                ctx.lineWidth = 3.0;
                                ctx.strokeStyle = val > 55 ? Theme.accentLight : Theme.accent;
                                ctx.globalAlpha = val > 2 ? 0.92 : 0.30;
                                ctx.beginPath();
                                ctx.moveTo(x1, y1);
                                ctx.lineTo(x2, y2);
                                ctx.stroke();
                            }
                            ctx.globalAlpha = 1.0;
                        }
                    }

                    // Vinilo giratorio con halo de acento
                    Rectangle {
                        id: vinylDisc
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -10
                        width: 130
                        height: 130
                        radius: 65
                        color: "#090d16"
                        border.width: 2.5
                        border.color: Theme.accent

                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: 8000
                            loops: Animation.Infinite
                            running: hubWin.isPlaying && Theme.hubOpen && hubWin.currentTab === "media"
                        }

                        ClippingRectangle {
                            anchors.centerIn: parent
                            width: 92
                            height: 92
                            radius: 46
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Image {
                                anchors.fill: parent
                                visible: status === Image.Ready
                                source: (hubWin.player && hubWin.player.trackArtUrl) ? hubWin.player.trackArtUrl : ""
                                fillMode: Image.PreserveAspectCrop
                                opacity: 0.85
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 36
                            height: 36
                            radius: 18
                            color: Theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: "✦"
                                color: "#090d16"
                                font.family: Theme.fontSans
                                font.pixelSize: 15
                                font.bold: true
                            }
                        }
                    }

                    // Mini espectro de 12 barras inferior
                    Row {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: 44
                        spacing: 5

                        Repeater {
                            model: 12
                            delegate: Item {
                                required property int index
                                width: 11
                                height: 44
                                readonly property real bVal: Number((Theme.audioBands && Theme.audioBands[index * 2]) || 0)
                                readonly property real barH: hubWin.isPlaying ? Math.max(8, Math.min(42, 8 + (bVal / 100.0) * 34)) : 8

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 4
                                    color: Qt.rgba(1, 1, 1, 0.04)
                                }

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: barH
                                    radius: 4
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#a855f7" }
                                        GradientStop { position: 1.0; color: "#38bdf8" }
                                    }
                                    Behavior on height { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                    }
                }

                // Columna Derecha: Título, Letra/EQ, Panel central, Progreso, Controles
                Column {
                    width: parent.width - 264
                    height: parent.height
                    spacing: 10

                    // Fila Título + Botones Letra / EQ
                    Item {
                        width: parent.width
                        height: 44

                        Column {
                            anchors.left: parent.left
                            anchors.right: mediaModeRow.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                width: parent.width
                                text: hubWin.trackTitle
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 17
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: hubWin.trackArtist
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            id: mediaModeRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Repeater {
                                model: [
                                    { id: "lyrics", label: "󰲸  Letra" },
                                    { id: "eq",     label: "󰓃  EQ" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool act: hubWin.mediaSubTab === modelData.id
                                    width: mTabTxt.implicitWidth + 20
                                    height: 28
                                    radius: 14
                                    color: act ? Theme.accent : (mTabHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : Theme.cardBg)
                                    border.width: 1
                                    border.color: act ? Theme.accentLight : Theme.borderSubtle
                                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                    Text {
                                        id: mTabTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: act ? "#090d16" : Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    HoverHandler { id: mTabHov }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hubWin.mediaSubTab = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Caja central: Letra / Información o Ecualizador 7 bandas
                    Rectangle {
                        width: parent.width
                        height: 156
                        radius: 18
                        color: Qt.rgba(0, 0, 0, 0.30)
                        border.width: 1
                        border.color: Theme.borderSubtle

                        // Subvista Letra en vivo (LRCLIB sincronizada o texto)
                        Item {
                            visible: hubWin.mediaSubTab === "lyrics"
                            anchors.fill: parent
                            anchors.margins: 12

                            ListView {
                                id: syncedList
                                anchors.fill: parent
                                visible: hubWin.syncedLyrics.length > 0
                                clip: true
                                spacing: 6
                                model: hubWin.syncedLyrics
                                currentIndex: hubWin.activeLyricIdx
                                highlightFollowsCurrentItem: true
                                preferredHighlightBegin: height * 0.35
                                preferredHighlightEnd: height * 0.65
                                highlightRangeMode: ListView.StrictlyEnforceRange
                                delegate: Text {
                                    required property var modelData
                                    required property int index
                                    readonly property bool isCur: index === hubWin.activeLyricIdx
                                    width: syncedList.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.text
                                    color: isCur ? Theme.accentLight : Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: isCur ? 14 : 12
                                    font.bold: isCur
                                    wrapMode: Text.WordWrap
                                }
                            }

                            Flickable {
                                anchors.fill: parent
                                visible: hubWin.syncedLyrics.length === 0 && hubWin.plainLyrics.length > 0
                                clip: true
                                contentWidth: width
                                contentHeight: plainLyricTxt.implicitHeight + 8
                                Text {
                                    id: plainLyricTxt
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: hubWin.plainLyrics
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    lineHeight: 1.4
                                    wrapMode: Text.WordWrap
                                }
                            }

                            Column {
                                visible: hubWin.syncedLyrics.length === 0 && hubWin.plainLyrics.length === 0
                                anchors.centerIn: parent
                                width: parent.width - 24
                                spacing: 6
                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: hubWin.lyricsLoading ? "Buscando letra en línea..." : (hubWin.isPlaying ? ("▶ " + hubWin.trackTitle) : "Reproduce música para ver la letra")
                                    color: Theme.accentLight
                                    font.family: Theme.fontSans
                                    font.pixelSize: 13
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: hubWin.lyricsLoading ? "LRCLIB • Sincronizando" : (hubWin.player ? "Letra no encontrada para esta pista" : "Audio PipeWire + MPRIS2")
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                }
                            }
                        }

                        // Subvista EQ: Ecualizador paramétrico real PipeWire 7 bandas + Manual + Presets
                        Column {
                            visible: hubWin.mediaSubTab === "eq"
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 5
                                Repeater {
                                    model: [
                                        { id: "flat",     label: "Flat" },
                                        { id: "balanced", label: "Aphelio" },
                                        { id: "bass",     label: "Bass" },
                                        { id: "vocal",    label: "Vocal" },
                                        { id: "club",     label: "Club" },
                                        { id: "rock",     label: "Rock" },
                                        { id: "soft",     label: "Suave" },
                                        { id: "manual",   label: "Manual" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: hubWin.eqPreset === modelData.id
                                        width: eqpTxt.implicitWidth + 13
                                        height: 21
                                        radius: 10
                                        color: act ? Theme.accent : (eqpHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07))
                                        Text {
                                            id: eqpTxt
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: act ? "#090d16" : Theme.textSecondary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                        HoverHandler { id: eqpHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: hubWin.selectEqPreset(modelData.id)
                                        }
                                    }
                                }
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                height: 104
                                spacing: 18

                                Repeater {
                                    model: ["60", "170", "310", "600", "1k", "3k", "12k"]
                                    delegate: Column {
                                        required property string modelData
                                        required property int index
                                        readonly property real gainDb: Number(hubWin.eqGains[index] || 0)
                                        readonly property real norm: (gainDb + 12.0) / 24.0
                                        width: 30
                                        spacing: 2

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: (gainDb > 0 ? "+" : "") + Math.round(gainDb)
                                            color: gainDb === 0 ? Theme.textMuted : Theme.accentLight
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            font.bold: true
                                        }

                                        Item {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 26
                                            height: 70

                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 10
                                                height: parent.height
                                                radius: 5
                                                color: Qt.rgba(1, 1, 1, 0.10)

                                                // Línea central 0 dB
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: 14
                                                    height: 1
                                                    color: Qt.rgba(1, 1, 1, 0.25)
                                                }

                                                Rectangle {
                                                    anchors.bottom: parent.bottom
                                                    width: parent.width
                                                    height: Math.max(6, parent.height * norm)
                                                    radius: 5
                                                    gradient: Gradient {
                                                        GradientStop { position: 0.0; color: Theme.accentLight }
                                                        GradientStop { position: 1.0; color: Theme.accent }
                                                    }
                                                }
                                            }

                                            // Perilla circular arrastrable
                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                y: Math.max(0, Math.min(parent.height - 12, (1.0 - norm) * (parent.height - 12)))
                                                width: 14
                                                height: 12
                                                radius: 6
                                                color: "#ffffff"
                                                border.width: 2
                                                border.color: Theme.accent
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                function updateFromY(my) {
                                                    const ratio = 1.0 - Math.max(0.0, Math.min(1.0, my / height));
                                                    const db = Math.round(ratio * 24.0 - 12.0);
                                                    const next = hubWin.eqGains.slice();
                                                    next[index] = db;
                                                    hubWin.eqGains = next;
                                                    hubWin.eqPreset = "manual";
                                                }
                                                onPressed: function(m) { updateFromY(m.y); }
                                                onPositionChanged: function(m) { if (pressed) updateFromY(m.y); }
                                                onReleased: hubWin.applyEqGains()
                                            }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData
                                            color: Theme.textMuted
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Barra de progreso ondulada (squiggly Material You) con tiempos
                    Row {
                        width: parent.width
                        height: 22
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: hubWin.formatTime(hubWin.trackPos)
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }

                        Canvas {
                            id: squigglyProgress
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 84
                            height: 16
                            readonly property real ratio: hubWin.trackLen > 0 ? Math.max(0.0, Math.min(1.0, hubWin.trackPos / hubWin.trackLen)) : 0.0
                            readonly property int phase: hubWin.waveTick
                            onRatioChanged: requestPaint()
                            onPhaseChanged: if (hubWin.isPlaying) requestPaint()
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                const cy = height / 2;
                                const activeW = Math.max(0, width * ratio);

                                // Pista restante recta
                                ctx.beginPath();
                                ctx.lineWidth = 3;
                                ctx.lineCap = "round";
                                ctx.strokeStyle = "rgba(255,255,255,0.14)";
                                ctx.moveTo(activeW, cy);
                                ctx.lineTo(width, cy);
                                ctx.stroke();

                                // Pista activa ondulada si está reproduciendo (o recta si está en pausa)
                                if (activeW > 2) {
                                    const grad = ctx.createLinearGradient(0, 0, Math.max(20, activeW), 0);
                                    grad.addColorStop(0.0, "#a855f7");
                                    grad.addColorStop(1.0, "#38bdf8");
                                    ctx.beginPath();
                                    ctx.lineWidth = 3.2;
                                    ctx.strokeStyle = grad;
                                    if (hubWin.isPlaying) {
                                        const amp = 3.2;
                                        const freq = 0.22;
                                        const ph = phase * 0.52;
                                        for (let x = 0; x <= activeW; x += 2) {
                                            const y = cy + Math.sin(x * freq - ph) * amp;
                                            if (x === 0) ctx.moveTo(x, y);
                                            else ctx.lineTo(x, y);
                                        }
                                    } else {
                                        ctx.moveTo(0, cy);
                                        ctx.lineTo(activeW, cy);
                                    }
                                    ctx.stroke();

                                    // Indicador vertical/punto Material You
                                    ctx.beginPath();
                                    ctx.fillStyle = "#ffffff";
                                    ctx.arc(Math.min(width - 4, activeW), cy, 4, 0, Math.PI * 2);
                                    ctx.fill();
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: hubWin.formatTime(hubWin.trackLen)
                            color: Theme.textMuted
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }
                    }

                    // Botones de transporte + slider compacto de volumen
                    Item {
                        width: parent.width
                        height: 48

                        Row {
                            anchors.centerIn: parent
                            spacing: 14
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 38
                                height: 38
                                radius: 19
                                color: prevHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰒮"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 16
                                }
                                HoverHandler { id: prevHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (hubWin.player) hubWin.player.previous();
                                        else {
                                            Quickshell.execDetached(["playerctl", "previous"]);
                                            Theme.notify("Media", "Sin reproductor activo", "Abre un reproductor compatible con MPRIS2.");
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 46
                                height: 46
                                radius: 23
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: playBtnHov.hovered ? Theme.accentLight : "#a855f7" }
                                    GradientStop { position: 1.0; color: Theme.accent }
                                }
                                scale: playBtnHov.hovered ? 1.06 : 1.0
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Text {
                                    anchors.centerIn: parent
                                    text: hubWin.isPlaying ? "󰏤" : "󰐊"
                                    color: "#090d16"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 20
                                }
                                HoverHandler { id: playBtnHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (hubWin.player) hubWin.player.togglePlaying();
                                        else {
                                            Quickshell.execDetached(["playerctl", "play-pause"]);
                                            Theme.notify("Media", "Sin reproductor activo", "Inicia audio o video para reproducir.");
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 38
                                height: 38
                                radius: 19
                                color: nextHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.cardBg
                                border.width: 1
                                border.color: Theme.borderSubtle
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰒭"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 16
                                }
                                HoverHandler { id: nextHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (hubWin.player) hubWin.player.next();
                                        else {
                                            Quickshell.execDetached(["playerctl", "next"]);
                                            Theme.notify("Media", "Sin reproductor activo", "Abre un reproductor compatible con MPRIS2.");
                                        }
                                    }
                                }
                            }
                        }

                        PillSlider {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 128
                            height: 30
                            iconGlyph: Theme.muted ? "󰖁" : "󰕾"
                            minValue: 0
                            maxValue: 100
                            value: Theme.volumePct
                            onMoved: function(nv) {
                                Theme.volumePct = nv;
                                if (nv > 0 && Theme.muted) Theme.muted = false;
                                Quickshell.execDetached(["bash", "-c", "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 2>/dev/null; wpctl set-volume @DEFAULT_AUDIO_SINK@ " + nv + "% 2>/dev/null || true"]);
                            }
                        }
                    }
                }
            }

            // TAB 3: PERFORMANCE (Cockpit Bento: Hero Térmico + Gráfica Multi-trazo + 3 Anillos + Controles)
            Column {
                id: perfTab
                visible: hubWin.currentTab === "performance"
                width: parent.width
                height: parent.height - 68
                spacing: 12

                Connections {
                    target: Theme
                    function onCpuHistChanged() {
                        if (hubWin.visible && hubWin.currentTab === "performance") perfChart.requestPaint();
                    }
                }

                // 1. HERO SUPERIOR: Perfil Térmico + Gráfica Multi-trazo en vivo
                Rectangle {
                    width: parent.width
                    height: 152
                    radius: 22
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.borderSubtle
                    clip: true

                    Rectangle {
                        width: 260; height: 180; radius: 130
                        x: -20; y: -20
                        opacity: 0.14
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.accent }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        // Izquierda: Lectura térmica + frecuencia + estado
                        Column {
                            width: 210
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                text: "PERFIL TÉRMICO"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                            }

                            Row {
                                spacing: 10
                                Text {
                                    id: tempReadoutTxt
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Theme.tempStr
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 30
                                    font.bold: true
                                }
                                Text {
                                    id: freqTxt
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Theme.cpuFreqMhz ? String(Theme.cpuFreqMhz) : ""
                                    color: Theme.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
                                }
                            }

                            Rectangle {
                                height: 24
                                width: thermPillRow.implicitWidth + 18
                                radius: 12
                                color: Qt.rgba(52 / 255, 211 / 255, 153 / 255, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(52 / 255, 211 / 255, 153 / 255, 0.35)

                                Row {
                                    id: thermPillRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: "#34d399" }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Óptimo · " + (Theme.powerProfile === "performance" ? "Turbo" : (Theme.powerProfile === "power-saver" ? "Silencio" : "Equilibrado"))
                                        color: "#6ee7b7"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }
                            }
                        }

                        // Derecha: Gráfica multi-trazo en vivo (CPU / RAM / GPU)
                        Item {
                            width: parent.width - 226
                            height: parent.height

                            Canvas {
                                id: perfChart
                                anchors.fill: parent
                                anchors.rightMargin: 64
                                onVisibleChanged: if (visible) requestPaint()
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);

                                    // Rejilla sutil
                                    ctx.strokeStyle = "rgba(255,255,255,0.06)";
                                    ctx.lineWidth = 1;
                                    for (let r = 1; r <= 3; r++) {
                                        const gy = (height / 4) * r;
                                        ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke();
                                    }
                                    for (let c = 1; c <= 6; c++) {
                                        const gx = (width / 7) * c;
                                        ctx.beginPath(); ctx.moveTo(gx, 0); ctx.lineTo(gx, height); ctx.stroke();
                                    }

                                    // Auto-escala Y para que valores bajos (ej. 1-15%) no queden planos abajo
                                    const cArr = (Theme.cpuHist && Theme.cpuHist.length >= 2) ? Theme.cpuHist : [Theme.cpuPct, Theme.cpuPct];
                                    const rArr = (Theme.ramHist && Theme.ramHist.length >= 2) ? Theme.ramHist : [Theme.ramPct, Theme.ramPct];
                                    const gArr = (Theme.gpuHist && Theme.gpuHist.length >= 2) ? Theme.gpuHist : [Theme.gpuPct, Theme.gpuPct];
                                    let peak = 20;
                                    const allArrs = [cArr, rArr, gArr];
                                    for (let a = 0; a < allArrs.length; a++) {
                                        const s = allArrs[a] || [];
                                        for (let i = 0; i < s.length; i++) {
                                            if (s[i] > peak) peak = s[i];
                                        }
                                    }
                                    const maxY = Math.min(100, peak * 1.35);

                                    function drawSeries(arr, colHex, fillRgba) {
                                        if (!arr || arr.length < 2) return;
                                        const n = arr.length;
                                        const stepX = width / (n - 1);
                                        let lastX = 0, lastY = height - 8;
                                        ctx.beginPath();
                                        for (let i = 0; i < n; i++) {
                                            const px = i * stepX;
                                            const norm = Math.max(0.02, Math.min(1.0, arr[i] / maxY));
                                            const py = height - 8 - (norm * (height - 18));
                                            if (i === 0) ctx.moveTo(px, py);
                                            else {
                                                const prevX = (i - 1) * stepX;
                                                const prevNorm = Math.max(0.02, Math.min(1.0, arr[i - 1] / maxY));
                                                const prevY = height - 8 - (prevNorm * (height - 18));
                                                const cx = (prevX + px) / 2;
                                                ctx.bezierCurveTo(cx, prevY, cx, py, px, py);
                                            }
                                            if (i === n - 1) { lastX = px; lastY = py; }
                                        }
                                        ctx.lineWidth = 2.2;
                                        ctx.strokeStyle = colHex;
                                        ctx.stroke();

                                        ctx.lineTo(width, height);
                                        ctx.lineTo(0, height);
                                        ctx.closePath();
                                        ctx.fillStyle = fillRgba;
                                        ctx.fill();

                                        // Punto brillante actual al final de la curva
                                        ctx.beginPath();
                                        ctx.fillStyle = colHex;
                                        ctx.arc(Math.max(4, lastX - 3), lastY, 3.2, 0, Math.PI * 2);
                                        ctx.fill();
                                    }

                                    drawSeries(rArr, "#a855f7", "rgba(168, 85, 247, 0.11)");
                                    drawSeries(gArr, "#34d399", "rgba(52, 211, 153, 0.11)");
                                    drawSeries(cArr, "#38bdf8", "rgba(56, 189, 248, 0.15)");
                                }
                            }

                            Column {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Text { text: "CPU " + Theme.cpuPct + "%"; color: "#38bdf8"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                                Text { text: "RAM " + Theme.ramPct + "%"; color: "#a855f7"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                                Text { text: "GPU " + Theme.gpuPct + "%"; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                            }
                        }
                    }
                }

                // 2. TIRA BENTO DE 3 TARJETAS SIMÉTRICAS (CPU / RAM / GPU)
                Row {
                    width: parent.width
                    height: 158
                    spacing: 12

                    Repeater {
                        model: [
                            { title: "CPU", val: Theme.cpuPct, sub: Theme.cpuModel + (Theme.cpuFreqMhz ? " · " + Theme.cpuFreqMhz : ""), col: "#38bdf8" },
                            { title: "RAM", val: Theme.ramPct, sub: Theme.ramUsed + " usada · Memoria", col: "#a855f7" },
                            { title: "GPU", val: Theme.gpuPct, sub: Theme.gpuModel || "Wayland Compositor", col: "#34d399" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property real pct: Math.max(0, Math.min(100, Number(modelData.val) || 0))
                            width: (parent.width - 24) / 3
                            height: parent.height
                            radius: 20
                            color: Theme.cardBg
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 24
                                spacing: 7

                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 78
                                    height: 78

                                    Canvas {
                                        anchors.fill: parent
                                        property real animPct: pct
                                        Behavior on animPct { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                        onAnimPctChanged: requestPaint()
                                        onVisibleChanged: if (visible) requestPaint()
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            const ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            const cx = width / 2, cy = height / 2, r = 32;
                                            ctx.lineWidth = 7;
                                            ctx.lineCap = "round";
                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                            ctx.strokeStyle = "rgba(255,255,255,0.09)";
                                            ctx.stroke();

                                            const sweep = Math.max(0.08, (animPct / 100.0) * Math.PI * 2);
                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + sweep);
                                            ctx.strokeStyle = modelData.col;
                                            ctx.stroke();
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: Math.round(pct) + "%"
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 16
                                        font.bold: true
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.title
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 13
                                    font.bold: true
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.sub
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                // 3. BARRA INFERIOR: Selector de Perfil + Monitor btop + Aphelio Doctor
                Item {
                    width: parent.width
                    height: 44

                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 344
                        height: 40
                        radius: 20
                        color: Qt.rgba(0, 0, 0, 0.34)
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Row {
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: [
                                    { id: "power-saver", label: "Silencio" },
                                    { id: "balanced",    label: "Equilibrado" },
                                    { id: "performance", label: "Turbo" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isAct: Theme.powerProfile === modelData.id
                                    width: 110
                                    height: 32
                                    radius: 16
                                    color: isAct ? Theme.accent : (profBtnHov.hovered ? Qt.rgba(1, 1, 1, 0.09) : "transparent")
                                    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: isAct ? "#090d16" : Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    HoverHandler { id: profBtnHov }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Theme.powerProfile = modelData.id;
                                            Theme.turboActive = (modelData.id === "performance");
                                            Theme.settingsChanged();
                                            Quickshell.execDetached(["bash", "-c", "powerprofilesctl set '" + modelData.id + "' 2>/dev/null || true"]);
                                            Theme.notify("Rendimiento CPU", "Perfil: " + modelData.label, (modelData.id === "performance" && !Theme.hasPerformanceProfile) ? "Modo Turbo lógico activo (VM sin perfil performance de hardware)." : "Perfil de energía aplicado.");
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Rectangle {
                            width: btopLbl.implicitWidth + 24
                            height: 36
                            radius: 18
                            color: btopHov.hovered ? Theme.accentLight : Theme.accent
                            scale: btopHov.hovered ? 1.03 : 1.0
                            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                            Text {
                                id: btopLbl
                                anchors.centerIn: parent
                                text: "Monitor btop"
                                color: "#090d16"
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.bold: true
                            }
                            HoverHandler { id: btopHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Theme.hubOpen = false;
                                    Quickshell.execDetached(["kitty", "-e", "btop"]);
                                }
                            }
                        }

                        Rectangle {
                            width: docLbl.implicitWidth + 24
                            height: 36
                            radius: 18
                            color: docHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.cardBg
                            border.width: 1
                            border.color: docHov.hovered ? Theme.accent : Theme.borderSubtle
                            Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                            Text {
                                id: docLbl
                                anchors.centerIn: parent
                                text: "Aphelio Doctor"
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                font.bold: true
                            }
                            HoverHandler { id: docHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Theme.hubOpen = false;
                                    Quickshell.execDetached([
                                        "kitty", "-e", "bash", "-c",
                                        "sudo -n aphelio-hw-detect --status 2>/dev/null || (echo '=== Aphelio OS Hardware & Sistema ==='; uname -a; echo; lspci -k | grep -EA2 'VGA|3D|Network'); echo ''; read -p 'Presiona Enter para cerrar...'"
                                    ]);
                                }
                            }
                        }
                    }
                }
            }

            // TAB 4: WALLPAPERS (Barra unificada + Galería de Tarjetas + Guía inferior)
            Item {
                visible: hubWin.currentTab === "wallpapers"
                width: parent.width
                height: parent.height - 68

                // Barra de herramientas unificada
                Rectangle {
                    id: wallToolbar
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 44
                    radius: 18
                    color: Qt.rgba(0, 0, 0, 0.28)
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Item {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                id: folderPill
                                anchors.verticalCenter: parent.verticalCenter
                                width: 174
                                height: 30
                                radius: 15
                                color: fpHov.hovered ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1
                                border.color: (hubWin.folderDropdownOpen || fpHov.hovered) ? Theme.accent : Theme.borderSubtle

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰉋"
                                        color: Theme.accent
                                        font.family: Theme.fontMono
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 36
                                        text: hubWin.shortFolderLabel(Theme.wallpaperFolder)
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰅀"
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        rotation: hubWin.folderDropdownOpen ? 180 : 0
                                        Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    }
                                }

                                HoverHandler { id: fpHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hubWin.schemeModalOpen = false;
                                        hubWin.folderDropdownOpen = !hubWin.folderDropdownOpen;
                                    }
                                }
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: pickTxt.implicitWidth + 22
                                height: 30
                                radius: 15
                                color: pickHov.hovered ? "#ffffff" : "#f7f2e6"
                                scale: pickHov.hovered ? 1.02 : 1.0
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                Text {
                                    id: pickTxt
                                    anchors.centerIn: parent
                                    text: "Elegir Carpeta"
                                    color: "#090d16"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                HoverHandler { id: pickHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hubWin.folderDropdownOpen = false;
                                        hubWin.schemeModalOpen = false;
                                        Theme.openFolderPicker();
                                    }
                                }
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: cntTxt.implicitWidth + 16
                                height: 26
                                radius: 13
                                color: Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.08)

                                Text {
                                    id: cntTxt
                                    anchors.centerIn: parent
                                    text: ((Theme.folderWallpapers && Theme.folderWallpapers.length > 0) ? Theme.folderWallpapers.length : Theme.recentWallpapers.length) + " fondos"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                }
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Rectangle {
                                id: schemePill
                                anchors.verticalCenter: parent.verticalCenter
                                width: 138
                                height: 30
                                radius: 15
                                color: schHov.hovered ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1
                                border.color: (hubWin.schemeModalOpen || schHov.hovered) ? Theme.accent : Theme.borderSubtle
                                Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰏘"
                                        color: Theme.accent
                                        font.family: Theme.fontMono
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 36
                                        text: hubWin.colorSchemeLabel(Theme.colorScheme)
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰅀"
                                        color: Theme.textMuted
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                        rotation: hubWin.schemeModalOpen ? 180 : 0
                                        Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    }
                                }

                                HoverHandler { id: schHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hubWin.folderDropdownOpen = false;
                                        hubWin.schemeSearch = "";
                                        hubWin.schemeModalOpen = !hubWin.schemeModalOpen;
                                    }
                                }
                            }

                            // Abrir carpeta en Dolphin
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 30
                                height: 30
                                radius: 15
                                color: openDolHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1
                                border.color: openDolHov.hovered ? Theme.accent : Theme.borderSubtle
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰝰"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 14
                                }
                                HoverHandler { id: openDolHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.hubOpen = false;
                                        const raw = String(Theme.wallpaperFolder || "/usr/share/aphelio/assets/wallpapers").replace(/'/g, "'\\''");
                                        Quickshell.execDetached(["bash", "-c", "F='" + raw + "'; case \"$F\" in \"~\"|\"~\"/*) F=\"${HOME}${F#\\~}\" ;; esac; [ -d \"$F\" ] || F=\"$HOME\"; QT_QPA_PLATFORMTHEME=kde QT_STYLE_OVERRIDE=Breeze exec dolphin \"$F\""]);
                                    }
                                }
                            }

                            // Abrir carrusel inmersivo
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 30
                                height: 30
                                radius: 15
                                color: carHov.hovered ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1
                                border.color: carHov.hovered ? Theme.accent : Theme.borderSubtle
                                Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "↔"
                                    color: carHov.hovered ? Theme.accentLight : Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                HoverHandler { id: carHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hubWin.folderDropdownOpen = false;
                                        Theme.hubOpen = false;
                                        Theme.carouselOpen = true;
                                    }
                                }
                            }
                        }
                    }
                }

                // Galería horizontal de tarjetas con scroll suave
                Flickable {
                    id: wallFlick
                    anchors.top: wallToolbar.bottom
                    anchors.topMargin: 12
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: wallHintPill.top
                    anchors.bottomMargin: 10
                    contentWidth: recentRow.implicitWidth
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    clip: true

                    Row {
                        id: recentRow
                        height: wallFlick.height
                        spacing: 10

                        Repeater {
                            model: {
                                const rec = [];
                                const seen = {};
                                const list = Theme.recentWallpapers || [];
                                for (let i = 0; i < list.length && rec.length < 5; i++) {
                                    const p = String(list[i] || "").trim();
                                    if (p && !seen[p]) { seen[p] = true; rec.push(p); }
                                }
                                const fld = Theme.folderWallpapers || [];
                                for (let j = 0; j < fld.length && rec.length < 5; j++) {
                                    const p = String(fld[j].path || "").trim();
                                    if (p && !seen[p]) { seen[p] = true; rec.push(p); }
                                }
                                return rec;
                            }

                            delegate: ClippingRectangle {
                                required property string modelData
                                readonly property bool isAct: Theme.currentWallpaper === modelData
                                readonly property bool isVid: Theme.isVideoFile(modelData)

                                width: Math.max(122, (wallFlick.width - 40) / 5)
                                height: recentRow.height
                                radius: 18
                                color: "#0b1220"
                                border.width: isAct ? 2 : 1
                                border.color: isAct ? Theme.accent : (rcHov.hovered ? Theme.accentLight : Theme.borderSubtle)
                                scale: rcHov.hovered ? 1.02 : 1.0

                                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                Behavior on border.color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                // Fondo gradiente para videos sin frame
                                Rectangle {
                                    visible: isVid
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Theme.accent }
                                        GradientStop { position: 1.0; color: "#0b172e" }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰕧"
                                        color: Qt.rgba(1, 1, 1, 0.85)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 32
                                    }
                                }

                                // Miniatura real de imagen
                                Image {
                                    visible: !isVid
                                    anchors.fill: parent
                                    source: isVid ? "" : ("file://" + modelData)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }

                                // Degradado inferior para legibilidad del nombre
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 58
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Qt.rgba(6 / 255, 10 / 255, 18 / 255, 0.94) }
                                    }
                                }

                                // Badge LIVE (video) o ✓ Activo
                                Rectangle {
                                    visible: isVid || isAct
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 8
                                    width: badgeTxt.implicitWidth + 14
                                    height: 22
                                    radius: 11
                                    color: Qt.rgba(8 / 255, 13 / 255, 24 / 255, 0.82)
                                    border.width: 1
                                    border.color: isAct ? Theme.accent : Theme.borderSubtle

                                    Text {
                                        id: badgeTxt
                                        anchors.centerIn: parent
                                        text: isVid ? "▶ LIVE" : "✓ Activo"
                                        color: isAct ? Theme.accentLight : Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 10
                                    horizontalAlignment: Text.AlignHCenter
                                    text: Theme.cleanWallName(modelData)
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.weight: isAct ? Font.Bold : Font.Medium
                                    elide: Text.ElideRight
                                }

                                HoverHandler { id: rcHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Theme.applyWallpaper(modelData)
                                }
                            }
                        }
                    }
                }

                // Guía inferior sutil
                Rectangle {
                    id: wallHintPill
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: wallHintTxt.implicitWidth + 24
                    height: 24
                    radius: 12
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.07)

                    Text {
                        id: wallHintTxt
                        anchors.centerIn: parent
                        text: "← → explorar  ·  Clic para aplicar fondo y paleta M3"
                        color: Theme.textMuted
                        font.family: Theme.fontSans
                        font.pixelSize: 10
                    }
                }

                // Desplegable rápido de carpetas de wallpapers
                Rectangle {
                    visible: hubWin.folderDropdownOpen
                    z: 20
                    anchors.top: wallToolbar.bottom
                    anchors.topMargin: 6
                    x: 82
                    width: 248
                    height: presetCol.implicitHeight + 12
                    radius: 16
                    color: Theme.panelBottom
                    border.width: 1
                    border.color: Theme.accent

                    Column {
                        id: presetCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 6
                        spacing: 3

                        Repeater {
                            model: [
                                { label: "󰸉  Aphelio Wallpapers", dir: "/usr/share/aphelio/assets/wallpapers" },
                                { label: "󰉏  Imágenes (~/Imágenes)", dir: "~/Imágenes" },
                                { label: "󰉍  Descargas (~/Descargas)", dir: "~/Descargas" },
                                { label: "󰋩  Fondos del Sistema", dir: "/usr/share/backgrounds" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: presetCol.width
                                height: 30
                                radius: 10
                                color: preHov.hovered ? Theme.accent : "transparent"

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: preHov.hovered ? "#090d16" : Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }

                                HoverHandler { id: preHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        hubWin.folderDropdownOpen = false;
                                        Theme.setWallpaperFolder(modelData.dir);
                                    }
                                }
                            }
                        }
                    }
                }

                // Modal flotante: Esquema de generación de fondo de pantalla
                Rectangle {
                    visible: hubWin.schemeModalOpen
                    z: 25
                    anchors.centerIn: parent
                    width: 400
                    height: 318
                    radius: 20
                    color: Theme.panelBottom
                    border.width: 1
                    border.color: Theme.accent

                    Column {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10

                        // Título + botón cerrar
                        Item {
                            width: parent.width
                            height: 28

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Esquema de generación de fondo de pantalla"
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28
                                height: 28
                                radius: 10
                                color: clsSchHov.hovered ? Theme.accentSoft : Theme.cardBg
                                border.width: 1
                                border.color: clsSchHov.hovered ? Theme.accent : Theme.borderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 16
                                }
                                HoverHandler { id: clsSchHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hubWin.schemeModalOpen = false
                                }
                            }
                        }

                        // Campo Buscar...
                        Rectangle {
                            width: parent.width
                            height: 36
                            radius: 10
                            color: Qt.rgba(0, 0, 0, 0.25)
                            border.width: schSearchInput.activeFocus ? 2 : 1
                            border.color: schSearchInput.activeFocus ? Theme.accent : Theme.borderSubtle

                            TextInput {
                                id: schSearchInput
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                verticalAlignment: TextInput.AlignVCenter
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                clip: true
                                text: hubWin.schemeSearch
                                onTextChanged: hubWin.schemeSearch = text
                                Keys.onEscapePressed: hubWin.schemeModalOpen = false

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Buscar..."
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    visible: schSearchInput.text.length === 0
                                }
                            }
                        }

                        // Lista desplazable de esquemas
                        ListView {
                            width: parent.width
                            height: parent.height - 84
                            clip: true
                            spacing: 4
                            model: {
                                const q = hubWin.schemeSearch.trim().toLowerCase();
                                if (!q) return hubWin.colorSchemes;
                                return hubWin.colorSchemes.filter(s => s.label.toLowerCase().includes(q) || s.id.toLowerCase().includes(q));
                            }

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isSel: Theme.colorScheme === modelData.id
                                width: ListView.view.width - 6
                                height: 34
                                radius: 10
                                color: isSel ? Theme.accent : (schItemHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: isSel ? "#090d16" : Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.weight: isSel ? Font.Bold : Font.Medium
                                }

                                HoverHandler { id: schItemHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.setColorScheme(modelData.id);
                                        hubWin.schemeModalOpen = false;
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

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

PanelWindow {
    id: taskViewWin

    visible: taskViewBody.opacity > 0.01 || Theme.overviewOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Theme.overviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "aphelio-task-view"

    property int selectedIndex: 0
    property string filterQuery: ""
    property string layoutMode: "coverflow" // "coverflow" | "grid"
    property bool showAllWorkspaces: false
    property bool launchingZoom: false
    property int snapRev: 0
    property var winWsMap: ({})

    function sanitizeId(s) {
        const raw = String(s || "w");
        let out = "";
        for (let i = 0; i < raw.length; i++) {
            const c = raw[i];
            const ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c === '-' || c === '_';
            out += ok ? c : "_";
        }
        return out.length > 0 ? out : "w";
    }

    function wsKeyFor(tl) {
        return (tl.appId || "app") + "::" + (tl.title || "win");
    }

    function syncWorkspaceMap() {
        const all = ToplevelManager.toplevels.values;
        const next = Object.assign({}, winWsMap);
        for (let i = 0; i < all.length; i++) {
            const k = wsKeyFor(all[i]);
            if (!next[k]) next[k] = Theme.activeWorkspace;
        }
        winWsMap = next;
    }

    Connections {
        target: ToplevelManager.toplevels
        function onValuesChanged() { taskViewWin.syncWorkspaceMap(); }
    }

    readonly property color ivory: Theme.accentLight
    readonly property color steel: Theme.textSecondary
    readonly property color themeSurface: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.88)
    readonly property color themeCardBg: Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.025), Math.min(1, Theme.surfaceBase.g + 0.025), Math.min(1, Theme.surfaceBase.b + 0.04), 0.95)
    readonly property color themeHoverBg: Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.05), Math.min(1, Theme.surfaceBase.g + 0.05), Math.min(1, Theme.surfaceBase.b + 0.07), 0.95)

    function appAccentFor(appId, title) {
        return Theme.accent;
    }

    readonly property var filteredToplevels: {
        const all = ToplevelManager.toplevels.values;
        const q = filterQuery.trim().toLowerCase();
        const curWs = Theme.activeWorkspace;
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const tl = all[i];
            const ws = winWsMap[wsKeyFor(tl)] || 1;
            if (!showAllWorkspaces && ws !== curWs) continue;
            if (q) {
                const hay = ((tl.title || "") + " " + (tl.appId || "")).toLowerCase();
                if (hay.indexOf(q) === -1) continue;
            }
            out.push(tl);
        }
        return out;
    }

    readonly property var overviewItems: {
        const out = [];
        for (let i = 0; i < filteredToplevels.length; i++) {
            const tl = filteredToplevels[i];
            out.push({
                isDesktop: false,
                tl: tl,
                appId: tl.appId || "",
                title: tl.title || "",
                activated: Boolean(tl.activated)
            });
        }
        const q = filterQuery.trim().toLowerCase();
        const dTitle = "Escritorio " + wsName(Theme.activeWorkspace);
        if (!q || dTitle.toLowerCase().indexOf(q) !== -1 || "escritorio desktop".indexOf(q) !== -1) {
            out.push({
                isDesktop: true,
                tl: null,
                appId: "desktop",
                title: dTitle,
                activated: false
            });
        }
        return out;
    }

    readonly property var selectedItem: (overviewItems.length > 0)
        ? overviewItems[Math.max(0, Math.min(overviewItems.length - 1, selectedIndex))]
        : null

    readonly property var selectedTl: (selectedItem && !selectedItem.isDesktop) ? selectedItem.tl : null

    readonly property color activeAuraColor: Theme.accent

    function wsName(idx) {
        return "E" + idx + " · " + (idx === 1 ? "Principal" : (idx === 2 ? "Dev" : (idx === 3 ? "Media" : "Espacio")));
    }

    function switchWs(idx) {
        if (Theme.activeWorkspace === idx) {
            Theme.overviewOpen = false;
            return;
        }
        Theme.activeWorkspace = idx;
        selectedIndex = 0;
        Quickshell.execDetached(["bash", "-c", "if command -v wtype >/dev/null; then wtype -M logo -k " + idx + " -m logo; fi"]);
    }

    function snapToplevel(tl, keyChar) {
        if (!tl) return;
        Theme.overviewOpen = false;
        tl.minimized = false;
        tl.activate();
        Quickshell.execDetached(["bash", "-c", "sleep 0.08 && wtype -M ctrl -M alt -k " + keyChar + " -m alt -m ctrl"]);
    }

    function launchSelected() {
        const item = selectedItem;
        if (!item) { Theme.overviewOpen = false; return; }
        if (item.isDesktop) {
            const all = ToplevelManager.toplevels.values;
            for (let i = 0; i < all.length; i++) {
                const ws = winWsMap[wsKeyFor(all[i])] || 1;
                if (ws === Theme.activeWorkspace) all[i].minimized = true;
            }
            Theme.overviewOpen = false;
            return;
        }
        launchingZoom = true;
        launchDelayTimer.targetTl = item.tl;
        launchDelayTimer.restart();
    }

    Timer {
        id: launchDelayTimer
        interval: 170
        repeat: false
        property var targetTl: null
        onTriggered: {
            if (targetTl) {
                targetTl.minimized = false;
                targetTl.activate();
            }
            taskViewWin.launchingZoom = false;
            Theme.overviewOpen = false;
        }
    }

    function closeSelected() {
        const item = selectedItem;
        if (!item || item.isDesktop || !item.tl) return;
        item.tl.close();
        if (selectedIndex > 0 && selectedIndex >= overviewItems.length - 1) {
            selectedIndex = selectedIndex - 1;
        }
    }

    function stepSelection(delta) {
        const n = overviewItems.length;
        if (n === 0) return;
        selectedIndex = (selectedIndex + delta + n) % n;
    }

    onVisibleChanged: {
        if (visible) {
            syncWorkspaceMap();
            launchingZoom = false;
            filterQuery = "";
            searchInput.text = "";
            selectedIndex = 0;
            snapRev++;
            const vis = filteredToplevels;
            for (let i = 0; i < vis.length; i++) {
                if (vis[i].activated) { selectedIndex = i; break; }
            }
            searchInput.forceActiveFocus();
        }
    }

    Rectangle {
        id: taskViewBody
        anchors.fill: parent
        color: "transparent"
        opacity: Theme.overviewOpen ? 1.0 : 0.0
        scale: Theme.overviewOpen ? 1.0 : 1.02

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        // Fondo sincronizado con Theme.surfaceBase
        Rectangle {
            anchors.fill: parent
            color: Theme.surfaceBase
        }

        Image {
            id: ovBgImg
            anchors.fill: parent
            sourceSize: Qt.size(160, 90)
            source: (taskViewWin.visible && Theme.currentWallpaper.length > 0 && !Theme.isVideoFile(Theme.currentWallpaper))
                ? ("file://" + Theme.currentWallpaper)
                : ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
            opacity: 0.22
            asynchronous: true
        }

        // Aura Ambiental Dinámica sincronizada con Theme.accent
        Rectangle {
            id: ambientAura
            anchors.fill: parent
            property color auraCol: Theme.accent
            Behavior on auraCol { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(ambientAura.auraCol.r, ambientAura.auraCol.g, ambientAura.auraCol.b, 0.16) }
                GradientStop { position: 0.6; color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.78) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.surfaceBase.r * 0.6, Theme.surfaceBase.g * 0.6, Theme.surfaceBase.b * 0.6, 0.94) }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Theme.overviewOpen = false
        }

        Column {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            // CABECERA OBSIDIANA + TIRA DE ESCRITORIOS VIRTUALES
            Column {
                width: Math.min(parent.width, 1260)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                Item {
                    width: parent.width
                    height: 42

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            height: 36
                            width: brandRow.implicitWidth + 26
                            radius: 18
                            color: taskViewWin.themeSurface
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Row {
                                id: brandRow
                                anchors.centerIn: parent
                                spacing: 8

                                IconImage {
                                    anchors.verticalCenter: parent.verticalCenter
                                    source: "file:///usr/share/aphelio/assets/aphelio-icon-256.png"
                                    implicitSize: 18
                                    mipmap: true
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Vista de Tareas"
                                    color: "#f4f4f5"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 20
                                    width: cntTxt.implicitWidth + 14
                                    radius: 10
                                    color: Qt.rgba(1, 1, 1, 0.08)
                                    Text {
                                        id: cntTxt
                                        anchors.centerIn: parent
                                        text: taskViewWin.overviewItems.length > 0
                                            ? ((taskViewWin.selectedIndex + 1) + " / " + taskViewWin.overviewItems.length)
                                            : "0 / 0"
                                        color: taskViewWin.ivory
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }
                            }
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            height: 36
                            width: exitLbl.implicitWidth + 22
                            radius: 18
                            color: exitHov.hovered ? taskViewWin.themeHoverBg : taskViewWin.themeSurface
                            border.width: 1
                            border.color: exitHov.hovered ? Theme.accent : Theme.borderSubtle
                            Text {
                                id: exitLbl
                                anchors.centerIn: parent
                                text: "← Escritorio (Esc)"
                                color: exitHov.hovered ? Theme.textPrimary : Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                            }
                            HoverHandler { id: exitHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Theme.overviewOpen = false
                            }
                        }
                    }

                    // Buscador
                    Rectangle {
                        anchors.centerIn: parent
                        width: 260
                        height: 36
                        radius: 18
                        color: taskViewWin.themeSurface
                        border.width: 1
                        border.color: searchInput.activeFocus ? Theme.accent : Theme.borderSubtle

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 8
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 14 }
                            TextInput {
                                id: searchInput
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 44
                                color: "#f4f4f5"
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                clip: true
                                onTextChanged: { taskViewWin.filterQuery = text; taskViewWin.selectedIndex = 0; }
                                Keys.onEscapePressed: Theme.overviewOpen = false
                                Keys.onReturnPressed: taskViewWin.launchSelected()
                                Keys.onEnterPressed: taskViewWin.launchSelected()
                                Keys.onDeletePressed: taskViewWin.closeSelected()
                                Keys.onTabPressed: taskViewWin.stepSelection(1)
                                Keys.onRightPressed: taskViewWin.stepSelection(1)
                                Keys.onLeftPressed: taskViewWin.stepSelection(-1)
                                Keys.onDownPressed: taskViewWin.stepSelection(taskViewWin.layoutMode === "grid" ? 3 : 1)
                                Keys.onUpPressed: taskViewWin.stepSelection(taskViewWin.layoutMode === "grid" ? -3 : -1)
                                Keys.onPressed: function(ev) {
                                    if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_5 && text.length === 0) {
                                        taskViewWin.switchWs(ev.key - Qt.Key_0);
                                        ev.accepted = true;
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Buscar app abierta..."
                                    color: "#71717a"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    visible: searchInput.text.length === 0
                                }
                            }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: String(taskViewWin.filteredToplevels.length); color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 10 }
                        }
                    }

                    // Derecha: Carrusel 3D vs Mosaico + Snap
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Rectangle {
                            height: 36
                            width: modeRow.implicitWidth + 10
                            radius: 18
                            color: taskViewWin.themeSurface
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Row {
                                id: modeRow
                                anchors.centerIn: parent
                                spacing: 4
                                Repeater {
                                    model: [
                                        { id: "coverflow", label: "Carrusel 3D" },
                                        { id: "grid",      label: "Mosaico" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: taskViewWin.layoutMode === modelData.id
                                        height: 26
                                        width: mLbl.implicitWidth + 20
                                        radius: 13
                                        color: act ? Theme.accent : "transparent"
                                        Text { id: mLbl; anchors.centerIn: parent; text: modelData.label; color: act ? Theme.surfaceBase : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: act }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: taskViewWin.layoutMode = modelData.id }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            height: 36
                            width: snpLbl.implicitWidth + 22
                            radius: 18
                            color: taskViewWin.themeSurface
                            border.width: 1
                            border.color: Theme.borderSubtle
                            Text { id: snpLbl; anchors.centerIn: parent; text: "󰖲  Snap"; color: taskViewWin.ivory; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.overviewOpen = false; Theme.snapOpen = true; } }
                        }
                    }
                }

                // Tira de Escritorios Virtuales
                Rectangle {
                    width: parent.width
                    height: 80
                    radius: 22
                    color: taskViewWin.themeSurface
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Row {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 10

                        Repeater {
                            model: [1, 2, 3, 4, 5]
                            delegate: Rectangle {
                                required property int modelData
                                readonly property bool act: Theme.activeWorkspace === modelData
                                width: 158
                                height: 62
                                radius: 14
                                color: taskViewWin.themeCardBg
                                border.width: act ? 1.5 : 1
                                border.color: act ? Theme.accent : (wsCardHov.hovered ? Theme.accentLight : Theme.borderSubtle)

                                HoverHandler { id: wsCardHov }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: taskViewWin.switchWs(modelData) }

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 4
                                    Item {
                                        width: parent.width; height: 14
                                        Text {
                                            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                                            text: "E" + modelData + " · " + (modelData === 1 ? "Principal" : (modelData === 2 ? "Dev" : (modelData === 3 ? "Media" : "Espacio")))
                                            color: act ? Theme.accentLight : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: act
                                        }
                                        Rectangle { visible: act; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: Theme.accent }
                                    }
                                    Row {
                                        width: parent.width; height: 26; spacing: 4
                                        readonly property var wsWins: {
                                            const all = ToplevelManager.toplevels.values;
                                            const out = [];
                                            for (let i = 0; i < all.length; i++) {
                                                if ((taskViewWin.winWsMap[taskViewWin.wsKeyFor(all[i])] || 1) === modelData) out.push(all[i]);
                                            }
                                            return out;
                                        }
                                        Repeater {
                                            model: parent.wsWins.slice(0, 4)
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: Math.max(24, (parent.width - 12) / Math.max(1, Math.min(4, parent.wsWins.length)))
                                                height: 24; radius: 6; color: Qt.rgba(1, 1, 1, 0.08)
                                                border.width: 1; border.color: taskViewWin.appAccentFor(modelData.appId, modelData.title)
                                                IconImage { anchors.centerIn: parent; source: Quickshell.iconPath(modelData.appId || "", "application-x-executable"); implicitSize: 13; mipmap: true }
                                            }
                                        }
                                        Text {
                                            visible: parent.wsWins.length === 0
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: act ? "Escritorio vacío" : "Cambiar →"
                                            color: "#52525b"; font.family: Theme.fontMono; font.pixelSize: 9
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: 140; height: 62; radius: 14
                            color: Theme.cardBg
                            border.width: 1; border.color: newDeskH.hovered ? Theme.accent : Theme.borderSubtle
                            HoverHandler { id: newDeskH }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const all = ToplevelManager.toplevels.values;
                                    for (let i = 0; i < all.length; i++) all[i].minimized = true;
                                    Theme.overviewOpen = false;
                                }
                            }
                            Column {
                                anchors.centerIn: parent; spacing: 2
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰇄"; color: newDeskH.hovered ? Theme.accentLight : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 16 }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Ver Escritorio"; color: newDeskH.hovered ? Theme.accentLight : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10 }
                            }
                        }
                    }
                }
            }

            // ESCENARIO CENTRAL: CARRUSEL 3D GRANDE O MOSAICO
            Item {
                width: Math.min(parent.width, 1260)
                height: parent.height - 205
                anchors.horizontalCenter: parent.horizontalCenter

                Row {
                    anchors.top: parent.top; anchors.left: parent.left; spacing: 10
                    visible: taskViewWin.overviewItems.length > 0
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Ventanas abiertas (" + taskViewWin.filteredToplevels.length + ")"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter; height: 24; width: focLbl.implicitWidth + 20; radius: 12
                        color: Qt.rgba(1, 1, 1, 0.08); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.15)
                        Text { id: focLbl; anchors.centerIn: parent; text: taskViewWin.selectedItem ? ("Enfocada: " + (taskViewWin.selectedItem.title || taskViewWin.selectedItem.appId)) : ""; color: taskViewWin.activeAuraColor; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true; width: Math.min(380, implicitWidth); elide: Text.ElideRight }
                    }
                }

                Rectangle {
                    visible: taskViewWin.overviewItems.length === 0
                    anchors.centerIn: parent; width: 440; height: 170; radius: 26
                    color: taskViewWin.themeSurface; border.width: 1; border.color: Theme.borderSubtle
                    Column {
                        anchors.centerIn: parent; spacing: 8
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰕰"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 34 }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Ninguna ventana coincide con tu búsqueda"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 14; font.bold: true }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Prueba con otro término o limpia el buscador"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 11 }
                    }
                }

                // MODO A: CARRUSEL 3D GRANDE Y FLUIDO
                Item {
                    id: coverflowStage
                    visible: taskViewWin.layoutMode === "coverflow" && taskViewWin.overviewItems.length > 0
                    anchors.fill: parent
                    anchors.topMargin: 28

                    Repeater {
                        model: taskViewWin.overviewItems
                        delegate: Rectangle {
                            id: cfCard
                            required property var modelData
                            required property int index
                            readonly property int offset: index - taskViewWin.selectedIndex
                            readonly property int absOff: Math.abs(offset)
                            readonly property bool isSel: offset === 0
                            readonly property color cardAcc: taskViewWin.appAccentFor(modelData.appId, modelData.title)
                            readonly property real tx: offset * 340
                            readonly property real rotAngle: Math.max(-32, Math.min(32, -offset * 20))
                            readonly property real cardScale: (isSel && taskViewWin.launchingZoom) ? 1.12 : (isSel ? 1.04 : Math.max(0.76, 1.0 - absOff * 0.11))

                            width: 560
                            height: 380
                            anchors.verticalCenter: parent.verticalCenter
                            x: (parent.width - width) / 2 + tx
                            z: 30 - absOff
                            opacity: (isSel && taskViewWin.launchingZoom) ? 0.0 : (absOff > 2 ? 0.0 : Math.max(0.45, 1.0 - absOff * 0.25))
                            visible: absOff <= 2
                            radius: 26
                            color: taskViewWin.themeCardBg
                            border.width: isSel ? 2 : 1.5
                            border.color: isSel ? Theme.accent : Theme.borderSubtle
                            clip: true

                            transform: [
                                Rotation {
                                    origin.x: cfCard.width / 2
                                    origin.y: cfCard.height / 2
                                    axis { x: 0; y: 1; z: 0 }
                                    angle: cfCard.rotAngle
                                    Behavior on angle { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                },
                                Scale {
                                    origin.x: cfCard.width / 2
                                    origin.y: cfCard.height / 2
                                    xScale: cfCard.cardScale
                                    yScale: cfCard.cardScale
                                    Behavior on xScale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    Behavior on yScale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                }
                            ]

                            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (cfCard.isSel) taskViewWin.launchSelected();
                                    else taskViewWin.selectedIndex = cfCard.index;
                                }
                            }

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 12

                                Row {
                                    width: parent.width
                                    spacing: 10
                                    IconImage { visible: !modelData.isDesktop; anchors.verticalCenter: parent.verticalCenter; source: Quickshell.iconPath(modelData.appId || "", "application-x-executable"); implicitSize: 28; mipmap: true }
                                    Rectangle {
                                        visible: modelData.isDesktop
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 28; height: 28; radius: 8
                                        color: Theme.accentSoft; border.width: 1; border.color: Theme.accent
                                        Text { anchors.centerIn: parent; text: "󰇄"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 15 }
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter; width: parent.width - 74; spacing: 1
                                        Text { width: parent.width; text: modelData.title || modelData.appId || "Ventana"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 14; font.bold: true; elide: Text.ElideRight }
                                        Text { width: parent.width; text: modelData.isDesktop ? "Escritorio" : ((modelData.appId || "wayland") + (modelData.activated ? " · Activa ahora" : "")); color: cfCard.cardAcc; font.family: Theme.fontMono; font.pixelSize: 10; elide: Text.ElideRight }
                                    }
                                    Rectangle {
                                        visible: !modelData.isDesktop
                                        anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: 14
                                        color: cfClsH.hovered ? "#f43f5e" : Qt.rgba(1, 1, 1, 0.08)
                                        Text { anchors.centerIn: parent; text: "✕"; color: "#ffffff"; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: cfClsH }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (modelData.tl) modelData.tl.close() }
                                    }
                                }

                                // Vista previa del contenido real de la ventana / escritorio
                                Rectangle {
                                    width: parent.width
                                    height: parent.height - 84
                                    radius: 16
                                    color: "#090b10"
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.09)
                                    clip: true

                                    // Vista previa limpia del escritorio
                                    Image {
                                        id: deskPreviewImg
                                        anchors.fill: parent
                                        visible: modelData.isDesktop && source !== ""
                                        source: (modelData.isDesktop && taskViewWin.visible && Theme.currentWallpaper.length > 0 && !Theme.isVideoFile(Theme.currentWallpaper))
                                            ? ("file://" + Theme.currentWallpaper)
                                            : ""
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                        asynchronous: true
                                    }

                                    // Captura real de esta ventana (Wayland ext_image_copy_capture)
                                    Image {
                                        id: snapPreviewImg
                                        anchors.fill: parent
                                        visible: !modelData.isDesktop && status === Image.Ready
                                        source: (!modelData.isDesktop && taskViewWin.visible && taskViewWin.snapRev > 0)
                                            ? ("file:///tmp/aphelio-win-" + taskViewWin.sanitizeId(modelData.appId) + ".ppm")
                                            : ""
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                        cache: false
                                    }

                                    // Vista previa enriquecida para ventanas en segundo plano
                                    Item {
                                        anchors.fill: parent
                                        visible: !modelData.isDesktop && !snapPreviewImg.visible

                                        Rectangle {
                                            anchors.fill: parent
                                            gradient: Gradient {
                                                GradientStop { position: 0.0; color: Qt.rgba(cfCard.cardAcc.r, cfCard.cardAcc.g, cfCard.cardAcc.b, 0.16) }
                                                GradientStop { position: 1.0; color: "#07090e" }
                                            }
                                        }

                                        // Mini barra de ventana + icono + título real
                                        Rectangle {
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            height: 28; color: Qt.rgba(1, 1, 1, 0.05)
                                            Row {
                                                anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                                Rectangle { width: 8; height: 8; radius: 4; color: "#f43f5e" }
                                                Rectangle { width: 8; height: 8; radius: 4; color: "#facc15" }
                                                Rectangle { width: 8; height: 8; radius: 4; color: "#34d399" }
                                            }
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.title || modelData.appId || "Aplicación"
                                                color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 10
                                                width: parent.width - 120; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                            }
                                        }

                                        Column {
                                            anchors.centerIn: parent
                                            anchors.verticalCenterOffset: 12
                                            spacing: 10
                                            IconImage { anchors.horizontalCenter: parent.horizontalCenter; source: Quickshell.iconPath(modelData.appId || "", "application-x-executable"); implicitSize: 64; mipmap: true }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: modelData.title || modelData.appId || "Ventana"
                                                color: "#e4e4e7"; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true
                                                width: 380; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }

                                Item {
                                    width: parent.width; height: 26
                                    Row {
                                        visible: !cfCard.modelData.isDesktop
                                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                        Repeater {
                                            model: [ { lbl: "◧ Izq", act: "1" }, { lbl: "◨ Der", act: "2" } ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: snpTxt.implicitWidth + 14; height: 24; radius: 8
                                                color: snpH.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.07)
                                                Text { id: snpTxt; anchors.centerIn: parent; text: modelData.lbl; color: "#d4d4d8"; font.pixelSize: 10 }
                                                HoverHandler { id: snpH }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: taskViewWin.snapToplevel(cfCard.modelData.tl, modelData.act) }
                                            }
                                        }
                                    }
                                    Rectangle {
                                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                        height: 24; width: cfOpenLbl.implicitWidth + 18; radius: 12
                                        color: cfCard.isSel ? Theme.accent : Theme.cardBg
                                        Text { id: cfOpenLbl; anchors.centerIn: parent; text: cfCard.isSel ? "↵ Abrir" : "E" + Theme.activeWorkspace; color: cfCard.isSel ? Theme.surfaceBase : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                        width: 44; height: 44; radius: 22; z: 40
                        color: prevH.hovered ? taskViewWin.themeHoverBg : taskViewWin.themeSurface
                        border.width: 1; border.color: prevH.hovered ? Theme.accent : Theme.borderSubtle
                        Text { anchors.centerIn: parent; text: "‹"; color: Theme.textPrimary; font.pixelSize: 22 }
                        HoverHandler { id: prevH }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: taskViewWin.stepSelection(-1) }
                    }
                    Rectangle {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        width: 44; height: 44; radius: 22; z: 40
                        color: nextH.hovered ? taskViewWin.themeHoverBg : taskViewWin.themeSurface
                        border.width: 1; border.color: nextH.hovered ? Theme.accent : Theme.borderSubtle
                        Text { anchors.centerIn: parent; text: "›"; color: Theme.textPrimary; font.pixelSize: 22 }
                        HoverHandler { id: nextH }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: taskViewWin.stepSelection(1) }
                    }
                }

                // MODO B: MOSAICO PANORÁMICO (3 COLUMNAS GRANDES)
                Flickable {
                    visible: taskViewWin.layoutMode === "grid" && taskViewWin.overviewItems.length > 0
                    anchors.fill: parent
                    anchors.topMargin: 32
                    contentWidth: width
                    contentHeight: mosaicGrid.implicitHeight + 20
                    clip: true

                    Grid {
                        id: mosaicGrid
                        width: parent.width
                        columns: taskViewWin.overviewItems.length <= 2 ? 2 : 3
                        columnSpacing: 20
                        rowSpacing: 20

                        Repeater {
                            model: taskViewWin.overviewItems
                            delegate: Rectangle {
                                id: mCard
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === taskViewWin.selectedIndex
                                readonly property color cardAcc: taskViewWin.appAccentFor(modelData.appId, modelData.title)
                                width: (mosaicGrid.width - (mosaicGrid.columns - 1) * 20) / mosaicGrid.columns
                                height: 280
                                radius: 24
                                color: taskViewWin.themeCardBg
                                border.width: isSel ? 2 : 1.5
                                border.color: isSel ? Theme.accent : Theme.borderSubtle
                                scale: isSel ? 1.02 : 1.0
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                HoverHandler { onHoveredChanged: if (hovered) taskViewWin.selectedIndex = mCard.index }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { taskViewWin.selectedIndex = mCard.index; taskViewWin.launchSelected(); }
                                }

                                Column {
                                    anchors.fill: parent; anchors.margins: 14; spacing: 10
                                    Row {
                                        width: parent.width; spacing: 8
                                        IconImage { visible: !modelData.isDesktop; anchors.verticalCenter: parent.verticalCenter; source: Quickshell.iconPath(modelData.appId || "", "application-x-executable"); implicitSize: 24; mipmap: true }
                                        Rectangle {
                                            visible: modelData.isDesktop
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 24; height: 24; radius: 6
                                            color: Theme.accentSoft; border.width: 1; border.color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "󰇄"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 13 }
                                        }
                                        Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; text: modelData.title || modelData.appId || "Ventana"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight }
                                        Rectangle {
                                            visible: !modelData.isDesktop
                                            anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26; radius: 13
                                            color: mClsH.hovered ? "#f43f5e" : Qt.rgba(1, 1, 1, 0.08)
                                            Text { anchors.centerIn: parent; text: "✕"; color: "#ffffff"; font.pixelSize: 10 }
                                            HoverHandler { id: mClsH }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (modelData.tl) modelData.tl.close() }
                                        }
                                    }
                                    Rectangle {
                                        width: parent.width; height: parent.height - 64; radius: 14; color: "#090b10"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08); clip: true
                                        Image {
                                            anchors.fill: parent
                                            visible: modelData.isDesktop && source !== ""
                                            source: (modelData.isDesktop && taskViewWin.visible && Theme.currentWallpaper.length > 0 && !Theme.isVideoFile(Theme.currentWallpaper))
                                                ? ("file://" + Theme.currentWallpaper)
                                                : ""
                                            fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true
                                        }
                                        Image {
                                            id: mSnapImg
                                            anchors.fill: parent
                                            visible: !modelData.isDesktop && status === Image.Ready
                                            source: (!modelData.isDesktop && taskViewWin.visible && taskViewWin.snapRev > 0)
                                                ? ("file:///tmp/aphelio-win-" + taskViewWin.sanitizeId(modelData.appId) + ".ppm")
                                                : ""
                                            fillMode: Image.PreserveAspectCrop; smooth: true; cache: false
                                        }
                                        IconImage { visible: !modelData.isDesktop && !mSnapImg.visible; anchors.centerIn: parent; source: Quickshell.iconPath(modelData.appId || "", "application-x-executable"); implicitSize: 52; mipmap: true }
                                    }
                                    Item {
                                        width: parent.width; height: 22
                                        Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: modelData.appId || "wayland"; color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10 }
                                        Rectangle {
                                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                            height: 22; width: mOpTxt.implicitWidth + 16; radius: 11
                                            color: mCard.isSel ? Theme.accent : Theme.cardBg
                                            Text { id: mOpTxt; anchors.centerIn: parent; text: mCard.isSel ? "↵ Abrir" : "E" + Theme.activeWorkspace; color: mCard.isSel ? Theme.surfaceBase : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // BARRA INFERIOR DE NAVEGACIÓN
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, 860)
                height: 38
                radius: 19
                color: taskViewWin.themeSurface
                border.width: 1
                border.color: Theme.borderSubtle

                Item {
                    anchors.fill: parent; anchors.leftMargin: 20; anchors.rightMargin: 20
                    Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: "← ↑ ↓ → Navegar apps   ·   Enter Abrir   ·   Supr Cerrar   ·   1–5 Espacio   ·   Esc Salir"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10 }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: Theme.accent }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Aphelio Wayland Overview"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 10 }
                    }
                }
            }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

PanelWindow {
    id: snapWin

    visible: snapPanel.opacity > 0.01 || Theme.snapOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Theme.snapOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "aphelio-snap-layouts"

    property var targetToplevel: null
    property var autoQueue: []
    property var previewRect: null // { x, y, w, h, label }
    property string dragZoneKey: ""

    readonly property var zoneDefs: [
        // Card 0: 50 / 50
        { card: 0, rx: 0.0,  ry: 0.0, rw: 0.5,  rh: 1.0, k: "1", l: "50% Izquierda", px: 0.0, py: 0.0, pw: 0.5, ph: 1.0 },
        { card: 0, rx: 0.5,  ry: 0.0, rw: 0.5,  rh: 1.0, k: "2", l: "50% Derecha",   px: 0.5, py: 0.0, pw: 0.5, ph: 1.0 },
        // Card 1: 65 / 35
        { card: 1, rx: 0.0,  ry: 0.0, rw: 0.65, rh: 1.0, k: "3", l: "65% Principal", px: 0.0,  py: 0.0, pw: 0.65, ph: 1.0 },
        { card: 1, rx: 0.65, ry: 0.0, rw: 0.35, rh: 1.0, k: "4", l: "35% Lateral",   px: 0.65, py: 0.0, pw: 0.35, ph: 1.0 },
        // Card 2: 3 Columns
        { card: 2, rx: 0.0,  ry: 0.0, rw: 0.33, rh: 1.0, k: "5", l: "Columna 1 (33%)", px: 0.0,  py: 0.0, pw: 0.33, ph: 1.0 },
        { card: 2, rx: 0.33, ry: 0.0, rw: 0.34, rh: 1.0, k: "6", l: "Columna 2 (34%)", px: 0.33, py: 0.0, pw: 0.34, ph: 1.0 },
        { card: 2, rx: 0.67, ry: 0.0, rw: 0.33, rh: 1.0, k: "7", l: "Columna 3 (33%)", px: 0.67, py: 0.0, pw: 0.33, ph: 1.0 },
        // Card 3: 50% + 2x25%
        { card: 3, rx: 0.0,  ry: 0.0, rw: 0.5,  rh: 1.0, k: "1", l: "50% Izquierda",     px: 0.0, py: 0.0, pw: 0.5, ph: 1.0 },
        { card: 3, rx: 0.5,  ry: 0.0, rw: 0.5,  rh: 0.5, k: "9", l: "Superior Der (25%)", px: 0.5, py: 0.0, pw: 0.5, ph: 0.5 },
        { card: 3, rx: 0.5,  ry: 0.5, rw: 0.5,  rh: 0.5, k: "b", l: "Inferior Der (25%)", px: 0.5, py: 0.5, pw: 0.5, ph: 0.5 },
        // Card 4: 2x2 Grid
        { card: 4, rx: 0.0,  ry: 0.0, rw: 0.5,  rh: 0.5, k: "8", l: "Sup Izq (25%)", px: 0.0, py: 0.0, pw: 0.5, ph: 0.5 },
        { card: 4, rx: 0.5,  ry: 0.0, rw: 0.5,  rh: 0.5, k: "9", l: "Sup Der (25%)", px: 0.5, py: 0.0, pw: 0.5, ph: 0.5 },
        { card: 4, rx: 0.0,  ry: 0.5, rw: 0.5,  rh: 0.5, k: "a", l: "Inf Izq (25%)", px: 0.0, py: 0.5, pw: 0.5, ph: 0.5 },
        { card: 4, rx: 0.5,  ry: 0.5, rw: 0.5,  rh: 0.5, k: "b", l: "Inf Der (25%)", px: 0.5, py: 0.5, pw: 0.5, ph: 0.5 },
        // Card 5: 80% / Max
        { card: 5, rx: 0.0,  ry: 0.0, rw: 0.5,  rh: 1.0, k: "c",   l: "Enfoque Centrado 80%", px: 0.1, py: 0.1, pw: 0.8, ph: 0.8 },
        { card: 5, rx: 0.5,  ry: 0.0, rw: 0.5,  rh: 1.0, k: "max", l: "Maximizar 100%",       px: 0.0, py: 0.0, pw: 1.0, ph: 1.0 }
    ]

    function hitZone(nx, ny) {
        if (nx < 0 || ny < 0 || snapWin.width <= 0 || snapWin.height <= 0) return null;
        const px = nx * snapWin.width;
        const py = ny * snapWin.height;
        // Row 2 inside snapPanel: margins=12, header=24, spacing=9 -> top = snapPanel.y + 45, height = 62
        const rowX = snapPanel.x + 12;
        const rowY = snapPanel.y + 12 + 24 + 9;
        const rowW = snapPanel.width - 24;
        const rowH = 62;
        if (px < rowX || px > rowX + rowW || py < rowY || py > rowY + rowH) return null;
        const cardW = (rowW - 40) / 6;
        const cardIdx = Math.floor((px - rowX) / (cardW + 8));
        if (cardIdx < 0 || cardIdx > 5) return null;
        const cardX = rowX + cardIdx * (cardW + 8);
        if (px > cardX + cardW) return null;
        const relX = (px - cardX) / cardW;
        const relY = (py - rowY) / rowH;
        for (let i = 0; i < zoneDefs.length; i++) {
            const z = zoneDefs[i];
            if (z.card === cardIdx && relX >= z.rx && relX <= z.rx + z.rw && relY >= z.ry && relY <= z.ry + z.rh) {
                return z;
            }
        }
        return null;
    }

    Connections {
        target: Theme
        function onSnapDragXChanged() {
            if (!Theme.snapOpen) return;
            const z = snapWin.hitZone(Theme.snapDragX, Theme.snapDragY);
            if (z) {
                snapWin.dragZoneKey = z.card + ":" + z.k;
                snapWin.setPreview(z.px, z.py, z.pw, z.ph, z.l);
            } else {
                snapWin.dragZoneKey = "";
                snapWin.clearPreview();
            }
        }
        function onSnapDragYChanged() {
            if (!Theme.snapOpen) return;
            const z = snapWin.hitZone(Theme.snapDragX, Theme.snapDragY);
            if (z) {
                snapWin.dragZoneKey = z.card + ":" + z.k;
                snapWin.setPreview(z.px, z.py, z.pw, z.ph, z.l);
            } else {
                snapWin.dragZoneKey = "";
                snapWin.clearPreview();
            }
        }
        function onSnapDropRequested(nx, ny) {
            if (!Theme.snapOpen) return;
            const z = snapWin.hitZone(nx, ny);
            snapWin.dragZoneKey = "";
            if (z) {
                snapWin.applyZone(z.k);
            }
        }
    }

    function setPreview(px, py, pw, ph, lbl) {
        previewRect = { x: px, y: py, w: pw, h: ph, label: lbl };
    }
    function clearPreview() {
        previewRect = null;
    }

    function findActiveToplevel() {
        const list = ToplevelManager.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].activated) return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    function otherToplevel(idx) {
        const list = ToplevelManager.toplevels.values;
        let count = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] === targetToplevel) continue;
            if (count === idx) return list[i];
            count++;
        }
        return null;
    }

    function applyZone(keyChar) {
        const tl = targetToplevel || findActiveToplevel();
        clearPreview();
        Theme.snapOpen = false;
        if (tl) {
            if (keyChar === "max") {
                tl.maximized = true;
                tl.activate();
                return;
            }
            tl.maximized = false;
            tl.activate();
            Quickshell.execDetached(["bash", "-c", "sleep 0.12 && wtype -M ctrl -M alt -k " + keyChar + " -m alt -m ctrl"]);
        } else {
            Quickshell.execDetached(["bash", "-c", "sleep 0.08 && wtype -M ctrl -M alt -k " + keyChar + " -m alt -m ctrl"]);
        }
    }

    function runAutoTile(keys) {
        const list = ToplevelManager.toplevels.values;
        if (list.length === 0) {
            Theme.notify("Multitarea", "Sin ventanas abiertas", "Abre 2 o más aplicaciones primero.");
            return;
        }
        const q = [];
        const n = Math.min(list.length, keys.length);
        for (let i = 0; i < n; i++) {
            q.push({ tl: list[i], key: keys[i] });
        }
        autoQueue = q;
        clearPreview();
        Theme.snapOpen = false;
        autoTileTimer.start();
    }

    Timer {
        id: autoTileTimer
        interval: 150
        repeat: true
        onTriggered: {
            if (!snapWin.autoQueue || snapWin.autoQueue.length === 0) {
                stop();
                return;
            }
            const item = snapWin.autoQueue.shift();
            if (item && item.tl) {
                item.tl.maximized = false;
                item.tl.minimized = false;
                item.tl.activate();
                Quickshell.execDetached(["bash", "-c", "sleep 0.06 && wtype -M ctrl -M alt -k " + item.key + " -m alt -m ctrl"]);
            }
            if (snapWin.autoQueue.length === 0) stop();
        }
    }

    onVisibleChanged: {
        if (visible) {
            targetToplevel = findActiveToplevel();
            clearPreview();
            snapPanel.forceActiveFocus();
        } else {
            clearPreview();
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Theme.snapOpen = false
    }

    // VISTA PREVIA FANTASMA EN VIVO SOBRE EL ESCRITORIO
    Rectangle {
        visible: Theme.snapOpen && snapWin.previewRect !== null
        x: snapWin.previewRect ? (snapWin.previewRect.x * snapWin.width + 8) : 0
        y: snapWin.previewRect ? (Theme.barHeight + 8 + snapWin.previewRect.y * (snapWin.height - Theme.barHeight - 16)) : 0
        width: snapWin.previewRect ? Math.max(40, snapWin.previewRect.w * snapWin.width - 16) : 0
        height: snapWin.previewRect ? Math.max(40, snapWin.previewRect.h * (snapWin.height - Theme.barHeight - 16)) : 0
        radius: 20
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
        border.width: 2.5
        border.color: Theme.accent
        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.centerIn: parent
            width: pvLbl.implicitWidth + 28
            height: 34
            radius: 17
            color: Qt.rgba(9 / 255, 13 / 255, 22 / 255, 0.88)
            border.width: 1
            border.color: Theme.accent
            Text {
                id: pvLbl
                anchors.centerIn: parent
                text: snapWin.previewRect ? snapWin.previewRect.label : ""
                color: Theme.accentLight
                font.family: Theme.fontMono
                font.pixelSize: 12
                font.bold: true
            }
        }
    }

    // BARRA COMPACTA FLOTANTE ESTILO WINDOWS 11+ (SUPERIOR)
    Rectangle {
        id: snapPanel
        anchors.top: parent.top
        anchors.topMargin: Theme.barHeight + 10
        anchors.horizontalCenter: parent.horizontalCenter
        width: 688
        height: 156
        radius: 22
        color: "transparent"
        border.width: 1
        border.color: Theme.borderSubtle
        focus: true
        Keys.onEscapePressed: Theme.snapOpen = false

        opacity: Theme.snapOpen ? 1.0 : 0.0
        scale: Theme.snapOpen ? 1.0 : 0.94
        y: Theme.snapOpen ? (Theme.barHeight + 10) : (Theme.barHeight - 6)

        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        FrostedGlass {
            anchors.fill: parent
            panelX: snapPanel.x
            panelY: snapPanel.y
            screenW: snapWin.width
            screenH: snapWin.height
            cornerRadius: 22
        }

        MouseArea {
            anchors.fill: parent
        }

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 9

            // 1. FILA SUPERIOR COMPACTA: VENTANAS ABIERTAS + ATAJO
            Item {
                width: parent.width
                height: 24

                Flickable {
                    anchors.left: parent.left
                    anchors.right: hintTxt.left
                    anchors.rightMargin: 10
                    height: 24
                    contentWidth: winPills.implicitWidth
                    clip: true

                    Row {
                        id: winPills
                        spacing: 6
                        Repeater {
                            model: ToplevelManager.toplevels.values
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: snapWin.targetToplevel === modelData
                                height: 24
                                width: Math.min(160, wLbl.implicitWidth + 28)
                                radius: 12
                                color: sel ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    IconImage {
                                        anchors.verticalCenter: parent.verticalCenter
                                        source: Quickshell.iconPath(modelData.appId || "", "application-x-executable")
                                        implicitSize: 13
                                        mipmap: true
                                    }
                                    Text {
                                        id: wLbl
                                        width: Math.min(115, implicitWidth)
                                        text: modelData.title || modelData.appId || "App"
                                        color: sel ? "#090d16" : Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: snapWin.targetToplevel = modelData
                                }
                            }
                        }
                    }
                }

                Text {
                    id: hintTxt
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Super+Z · Super+Flechas · Esc"
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                }
            }

            // 2. TIRA HORIZONTAL DE 6 DISEÑOS COMPACTOS (COMO WIN11, CON ICONOS DE APPS Y PREVIEW)
            Row {
                width: parent.width
                height: 62
                spacing: 8

                // Layout 1: 50 / 50
                Rectangle {
                    width: (parent.width - 40) / 6; height: parent.height; radius: 12
                    color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                    Row {
                        anchors.fill: parent; anchors.margins: 5; spacing: 4
                        Repeater {
                            model: [
                                { k: "1", l: "50% Izquierda", px: 0.0, py: 0.0, pw: 0.5, ph: 1.0, idx: 0 },
                                { k: "2", l: "50% Derecha",   px: 0.5, py: 0.0, pw: 0.5, ph: 1.0, idx: 1 }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property var tl: modelData.idx === 0 ? snapWin.targetToplevel : snapWin.otherToplevel(0)
                                width: (parent.width - 4) / 2; height: parent.height; radius: 6
                                color: (l1H.hovered || snapWin.dragZoneKey === ("0:" + modelData.k)) ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                                IconImage {
                                    visible: tl !== null && tl !== undefined
                                    anchors.centerIn: parent
                                    source: tl ? Quickshell.iconPath(tl.appId || "", "application-x-executable") : ""
                                    implicitSize: 15; mipmap: true
                                }
                                HoverHandler { id: l1H; onHoveredChanged: hovered ? snapWin.setPreview(modelData.px, modelData.py, modelData.pw, modelData.ph, modelData.l) : snapWin.clearPreview() }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone(modelData.k) }
                            }
                        }
                    }
                }

                // Layout 2: 65 / 35
                Rectangle {
                    width: (parent.width - 40) / 6; height: parent.height; radius: 12
                    color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                    Row {
                        anchors.fill: parent; anchors.margins: 5; spacing: 4
                        Rectangle {
                            width: (parent.width - 4) * 0.65; height: parent.height; radius: 6
                            color: (l2aH.hovered || snapWin.dragZoneKey === "1:3") ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                            IconImage {
                                visible: snapWin.targetToplevel !== null
                                anchors.centerIn: parent
                                source: snapWin.targetToplevel ? Quickshell.iconPath(snapWin.targetToplevel.appId || "", "application-x-executable") : ""
                                implicitSize: 15; mipmap: true
                            }
                            HoverHandler { id: l2aH; onHoveredChanged: hovered ? snapWin.setPreview(0.0, 0.0, 0.65, 1.0, "65% Principal") : snapWin.clearPreview() }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone("3") }
                        }
                        Rectangle {
                            width: (parent.width - 4) * 0.35; height: parent.height; radius: 6
                            color: (l2bH.hovered || snapWin.dragZoneKey === "1:4") ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                            HoverHandler { id: l2bH; onHoveredChanged: hovered ? snapWin.setPreview(0.65, 0.0, 0.35, 1.0, "35% Lateral") : snapWin.clearPreview() }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone("4") }
                        }
                    }
                }

                // Layout 3: 3 Columnas (1/3)
                Rectangle {
                    width: (parent.width - 40) / 6; height: parent.height; radius: 12
                    color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                    Row {
                        anchors.fill: parent; anchors.margins: 5; spacing: 3
                        Repeater {
                            model: [
                                { k: "5", l: "Columna 1 (33%)", px: 0.0,  py: 0.0, pw: 0.33, ph: 1.0 },
                                { k: "6", l: "Columna 2 (34%)", px: 0.33, py: 0.0, pw: 0.34, ph: 1.0 },
                                { k: "7", l: "Columna 3 (33%)", px: 0.67, py: 0.0, pw: 0.33, ph: 1.0 }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: (parent.width - 6) / 3; height: parent.height; radius: 5
                                color: (l3H.hovered || snapWin.dragZoneKey === ("2:" + modelData.k)) ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                                HoverHandler { id: l3H; onHoveredChanged: hovered ? snapWin.setPreview(modelData.px, modelData.py, modelData.pw, modelData.ph, modelData.l) : snapWin.clearPreview() }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone(modelData.k) }
                            }
                        }
                    }
                }

                // Layout 4: 50% + 2x25%
                Rectangle {
                    width: (parent.width - 40) / 6; height: parent.height; radius: 12
                    color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                    Row {
                        anchors.fill: parent; anchors.margins: 5; spacing: 4
                        Rectangle {
                            width: (parent.width - 4) / 2; height: parent.height; radius: 6
                            color: (l4aH.hovered || snapWin.dragZoneKey === "3:1") ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                            HoverHandler { id: l4aH; onHoveredChanged: hovered ? snapWin.setPreview(0.0, 0.0, 0.5, 1.0, "50% Izquierda") : snapWin.clearPreview() }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone("1") }
                        }
                        Column {
                            width: (parent.width - 4) / 2; height: parent.height; spacing: 3
                            Rectangle {
                                width: parent.width; height: (parent.height - 3) / 2; radius: 5
                                color: (l4bH.hovered || snapWin.dragZoneKey === "3:9") ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                                HoverHandler { id: l4bH; onHoveredChanged: hovered ? snapWin.setPreview(0.5, 0.0, 0.5, 0.5, "Superior Der (25%)") : snapWin.clearPreview() }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone("9") }
                            }
                            Rectangle {
                                width: parent.width; height: (parent.height - 3) / 2; radius: 5
                                color: (l4cH.hovered || snapWin.dragZoneKey === "3:b") ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                                HoverHandler { id: l4cH; onHoveredChanged: hovered ? snapWin.setPreview(0.5, 0.5, 0.5, 0.5, "Inferior Der (25%)") : snapWin.clearPreview() }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone("b") }
                            }
                        }
                    }
                }

                // Layout 5: Cuadrícula 2x2
                Rectangle {
                    width: (parent.width - 40) / 6; height: parent.height; radius: 12
                    color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                    Grid {
                        anchors.fill: parent; anchors.margins: 5; columns: 2; columnSpacing: 4; rowSpacing: 3
                        Repeater {
                            model: [
                                { k: "8", l: "Sup Izq (25%)", px: 0.0, py: 0.0, pw: 0.5, ph: 0.5 },
                                { k: "9", l: "Sup Der (25%)", px: 0.5, py: 0.0, pw: 0.5, ph: 0.5 },
                                { k: "a", l: "Inf Izq (25%)", px: 0.0, py: 0.5, pw: 0.5, ph: 0.5 },
                                { k: "b", l: "Inf Der (25%)", px: 0.5, py: 0.5, pw: 0.5, ph: 0.5 }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                width: (parent.width - 4) / 2; height: (parent.height - 3) / 2; radius: 5
                                color: (l5H.hovered || snapWin.dragZoneKey === ("4:" + modelData.k)) ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                                HoverHandler { id: l5H; onHoveredChanged: hovered ? snapWin.setPreview(modelData.px, modelData.py, modelData.pw, modelData.ph, modelData.l) : snapWin.clearPreview() }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone(modelData.k) }
                            }
                        }
                    }
                }

                // Layout 6: Enfoque 80% / Maximizar
                Rectangle {
                    width: (parent.width - 40) / 6; height: parent.height; radius: 12
                    color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                    Row {
                        anchors.fill: parent; anchors.margins: 5; spacing: 4
                        Rectangle {
                            width: (parent.width - 4) / 2; height: parent.height; radius: 6
                            color: (l6aH.hovered || snapWin.dragZoneKey === "5:c") ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                            Text { anchors.centerIn: parent; text: "80%"; color: l6aH.hovered ? "#090d16" : Theme.textSecondary; font.pixelSize: 9; font.bold: true }
                            HoverHandler { id: l6aH; onHoveredChanged: hovered ? snapWin.setPreview(0.1, 0.1, 0.8, 0.8, "Enfoque Centrado 80%") : snapWin.clearPreview() }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone("c") }
                        }
                        Rectangle {
                            width: (parent.width - 4) / 2; height: parent.height; radius: 6
                            color: (l6bH.hovered || snapWin.dragZoneKey === "5:max") ? Theme.accent : Qt.rgba(1, 1, 1, 0.10)
                            Text { anchors.centerIn: parent; text: "Max"; color: l6bH.hovered ? "#090d16" : Theme.textSecondary; font.pixelSize: 9; font.bold: true }
                            HoverHandler { id: l6bH; onHoveredChanged: hovered ? snapWin.setPreview(0.0, 0.0, 1.0, 1.0, "Maximizar 100%") : snapWin.clearPreview() }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: snapWin.applyZone("max") }
                        }
                    }
                }
            }

            // 3. FILA INFERIOR: AUTO-ACOMODAR TODAS EN 1 CLIC
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                height: 28
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Auto-acomodar:"
                    color: Theme.accentLight
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                    font.bold: true
                }

                Repeater {
                    model: [
                        { label: "󰕬  2 Ventanas",     keys: ["1", "2"] },
                        { label: "󰕭  3 Ventanas",     keys: ["1", "9", "b"] },
                        { label: "󰕮  3 Columnas",     keys: ["5", "6", "7"] },
                        { label: "󰕰  2×2 Grid",       keys: ["8", "9", "a", "b"] }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        height: 26
                        width: autoLbl.implicitWidth + 18
                        radius: 13
                        color: autoH.hovered ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: autoH.hovered ? "transparent" : Theme.borderSubtle
                        Text {
                            id: autoLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            color: autoH.hovered ? "#090d16" : Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            font.bold: true
                        }
                        HoverHandler { id: autoH }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: snapWin.runAutoTile(modelData.keys)
                        }
                    }
                }
            }
        }
    }
}

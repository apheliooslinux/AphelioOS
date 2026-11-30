import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."
import "../components"

Scope {
    id: edgeScope

    function runAction(cmdArgs) {
        Quickshell.execDetached(cmdArgs);
    }

    // 1. DOCK LATERAL DERECHO DE ENERGÍA (estrictamente anclado al borde derecho, auto-oculto)
    PanelWindow {
        id: rightPowerWin

        anchors {
            right: true
        }

        implicitWidth: 64
        implicitHeight: 210
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "aphelio-right-edge-dock"

        mask: Region {
            item: rightSensor
            regions: [
                Region { item: rightPowerPill }
            ]
        }

        Item {
            id: rightSensor
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 10
        }

        HoverHandler {
            id: rightEdgeHover
        }

        GlassPill {
            id: rightPowerPill
            width: 48
            height: 192
            radius: 24
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: rightEdgeHover.hovered ? 8 : -36

            Behavior on anchors.rightMargin {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }

            Column {
                anchors.centerIn: parent
                spacing: 8

                Repeater {
                    model: [
                        { glyph: "󰌾", tip: "Bloquear", danger: false, act: "lock" },
                        { glyph: "󰤄", tip: "Suspender", danger: false, act: "suspend" },
                        { glyph: "󰜉", tip: "Reiniciar", danger: false, act: "reboot" },
                        { glyph: "󰐥", tip: "Apagar", danger: true, act: "poweroff" }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        width: 36
                        height: 36
                        radius: 18
                        color: pBtnHover.hovered
                            ? (modelData.danger ? "#f43f5e" : Theme.accent)
                            : (modelData.danger ? Qt.rgba(244 / 255, 63 / 255, 94 / 255, 0.22) : Qt.rgba(1, 1, 1, 0.08))

                        Behavior on color {
                            ColorAnimation { duration: 200; easing.type: Easing.OutCubic }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.glyph
                            color: pBtnHover.hovered ? "#090d16" : (modelData.danger ? "#fda4af" : Theme.textPrimary)
                            font.family: Theme.fontMono
                            font.pixelSize: 16
                        }

                        HoverHandler { id: pBtnHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.act === "lock") {
                                    Theme.closePopovers();
                                    Theme.locked = true;
                                } else if (modelData.act === "suspend") {
                                    edgeScope.runAction(["systemctl", "suspend"]);
                                } else if (modelData.act === "reboot") {
                                    edgeScope.runAction(["systemctl", "reboot"]);
                                } else if (modelData.act === "poweroff") {
                                    edgeScope.runAction(["systemctl", "poweroff"]);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 2. DOCK LATERAL IZQUIERDO DE PIZARRA Y NOTAS (estrictamente anclado al borde izquierdo)
    PanelWindow {
        id: leftTriggerWin

        anchors {
            left: true
        }

        implicitWidth: 64
        implicitHeight: 162
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "aphelio-left-edge-dock"

        mask: Region {
            item: leftSensor
            regions: [
                Region { item: leftTriggerPill }
            ]
        }

        Item {
            id: leftSensor
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 10
        }

        HoverHandler {
            id: leftEdgeHover
        }

        GlassPill {
            id: leftTriggerPill
            width: 48
            height: 144
            radius: 24
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: leftEdgeHover.hovered ? 8 : -36

            Behavior on anchors.leftMargin {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }

            Column {
                anchors.centerIn: parent
                spacing: 8

                Repeater {
                    model: [
                        { glyph: "󰏘", tab: "draw" },
                        { glyph: "󰎞", tab: "notes" },
                        { glyph: "󰕮", tab: "widgets" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: 36
                        height: 36
                        radius: 18
                        color: lBtnHover.hovered ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)

                        Behavior on color {
                            ColorAnimation { duration: 200; easing.type: Easing.OutCubic }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.glyph
                            color: lBtnHover.hovered ? "#090d16" : Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 16
                        }

                        HoverHandler { id: lBtnHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (Theme.leftDrawerOpen && Theme.leftDrawerTab === modelData.tab) {
                                    Theme.leftDrawerOpen = false;
                                } else {
                                    Theme.leftDrawerTab = modelData.tab;
                                    Theme.leftDrawerOpen = true;
                                    if (modelData.tab === "widgets") Theme.widgetEditMode = true;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 3. DRAWER IZQUIERDO DE PIZARRA Y NOTAS RÁPIDAS PRO
    PanelWindow {
        id: leftDrawerWin

        visible: leftDrawerBody.opacity > 0.01 || Theme.leftDrawerOpen

        anchors {
            top: true
            left: true
            bottom: true
        }
        margins {
            top: 56
            left: 12
            bottom: 16
        }

        property bool expanded: false
        implicitWidth: expanded ? 620 : 440
        Behavior on implicitWidth {
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: (Theme.leftDrawerOpen && Theme.leftDrawerTab === "notes") ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        WlrLayershell.namespace: "aphelio-left-drawer"

        property string drawTool: "pen"      // pen | fineliner | brush | marker | line | rect | circle | arrow | select | eraser | eraser_obj
        property int strokeSize: 4           // 1 | 2 | 4 | 8 | 14
        property int eraserSize: 18          // 10 | 18 | 28 | 42
        property int selectedStrokeIdx: -1
        property real selDragX: 0
        property real selDragY: 0
        property color drawColor: Theme.accent
        property var strokes: []
        property var activeStroke: null
        property bool showGrid: true

        ListModel {
            id: notesModel
            ListElement { noteText: "Aphelio OS • Wayland + Quickshell nativo" }
        }

        function saveNotes() {
            const arr = [];
            for (let i = 0; i < notesModel.count; i++) {
                arr.push(notesModel.get(i).noteText);
            }
            const safeJson = JSON.stringify(arr).replace(/'/g, "'\\''");
            Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.config/aphelio\" && printf '%s' '" + safeJson + "' > \"$HOME/.config/aphelio/notes.json\""]);
        }

        function strokeBounds(st) {
            if (!st) return { minX: 0, minY: 0, maxX: 0, maxY: 0 };
            if (st.pts && st.pts.length > 0) {
                let minX = st.pts[0].x, maxX = st.pts[0].x, minY = st.pts[0].y, maxY = st.pts[0].y;
                for (let i = 1; i < st.pts.length; i++) {
                    if (st.pts[i].x < minX) minX = st.pts[i].x;
                    if (st.pts[i].x > maxX) maxX = st.pts[i].x;
                    if (st.pts[i].y < minY) minY = st.pts[i].y;
                    if (st.pts[i].y > maxY) maxY = st.pts[i].y;
                }
                return { minX: minX, minY: minY, maxX: maxX, maxY: maxY };
            }
            return {
                minX: Math.min(st.x1 || 0, st.x2 || 0),
                minY: Math.min(st.y1 || 0, st.y2 || 0),
                maxX: Math.max(st.x1 || 0, st.x2 || 0),
                maxY: Math.max(st.y1 || 0, st.y2 || 0)
            };
        }

        function hitTestStroke(x, y) {
            const tol = 14;
            for (let i = strokes.length - 1; i >= 0; i--) {
                const st = strokes[i];
                if (!st || st.tool === "eraser") continue;
                const b = strokeBounds(st);
                if (x >= b.minX - tol && x <= b.maxX + tol && y >= b.minY - tol && y <= b.maxY + tol) {
                    if (st.pts && st.pts.length > 0) {
                        for (let j = 0; j < st.pts.length; j++) {
                            const dx = st.pts[j].x - x;
                            const dy = st.pts[j].y - y;
                            if (dx * dx + dy * dy <= tol * tol) return i;
                        }
                    } else {
                        return i;
                    }
                }
            }
            return -1;
        }

        function drawStrokeItem(ctx, st, isSelected) {
            if (!st) return;
            ctx.save();
            if (st.tool === "eraser") {
                ctx.globalCompositeOperation = "destination-out";
                ctx.strokeStyle = "#000000";
                ctx.lineWidth = Math.max(8, st.size);
            } else if (st.tool === "marker") {
                ctx.globalAlpha = 0.35;
                ctx.strokeStyle = st.col;
                ctx.lineWidth = st.size * 3.0;
            } else if (st.tool === "brush") {
                ctx.globalAlpha = 0.86;
                ctx.strokeStyle = st.col;
                ctx.lineWidth = st.size * 1.9;
            } else if (st.tool === "fineliner") {
                ctx.globalAlpha = 1.0;
                ctx.strokeStyle = st.col;
                ctx.lineWidth = Math.max(1, st.size * 0.55);
            } else {
                ctx.globalAlpha = 1.0;
                ctx.strokeStyle = st.col;
                ctx.lineWidth = st.size;
            }
            ctx.lineCap = "round";
            ctx.lineJoin = "round";

            if (st.tool === "pen" || st.tool === "fineliner" || st.tool === "brush" || st.tool === "marker" || st.tool === "eraser") {
                if (!st.pts || st.pts.length < 1) { ctx.restore(); return; }
                ctx.beginPath();
                ctx.moveTo(st.pts[0].x, st.pts[0].y);
                if (st.pts.length === 1) {
                    ctx.lineTo(st.pts[0].x + 0.1, st.pts[0].y + 0.1);
                } else {
                    for (let i = 1; i < st.pts.length; i++) {
                        ctx.lineTo(st.pts[i].x, st.pts[i].y);
                    }
                }
                ctx.stroke();
            } else if (st.tool === "line") {
                ctx.beginPath();
                ctx.moveTo(st.x1, st.y1);
                ctx.lineTo(st.x2, st.y2);
                ctx.stroke();
            } else if (st.tool === "rect") {
                ctx.beginPath();
                ctx.rect(st.x1, st.y1, st.x2 - st.x1, st.y2 - st.y1);
                ctx.stroke();
            } else if (st.tool === "circle") {
                const cx = (st.x1 + st.x2) / 2;
                const cy = (st.y1 + st.y2) / 2;
                const rx = Math.abs(st.x2 - st.x1) / 2;
                const ry = Math.abs(st.y2 - st.y1) / 2;
                const r = Math.max(2, Math.sqrt(rx * rx + ry * ry));
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.stroke();
            } else if (st.tool === "arrow") {
                const dx = st.x2 - st.x1;
                const dy = st.y2 - st.y1;
                const angle = Math.atan2(dy, dx);
                const headLen = Math.max(10, st.size * 3.2);
                ctx.beginPath();
                ctx.moveTo(st.x1, st.y1);
                ctx.lineTo(st.x2, st.y2);
                ctx.lineTo(st.x2 - headLen * Math.cos(angle - Math.PI / 6), st.y2 - headLen * Math.sin(angle - Math.PI / 6));
                ctx.moveTo(st.x2, st.y2);
                ctx.lineTo(st.x2 - headLen * Math.cos(angle + Math.PI / 6), st.y2 - headLen * Math.sin(angle + Math.PI / 6));
                ctx.stroke();
            }
            if (isSelected) {
                const b = strokeBounds(st);
                ctx.globalCompositeOperation = "source-over";
                ctx.globalAlpha = 0.9;
                ctx.strokeStyle = Theme.accent;
                ctx.lineWidth = 1.5;
                ctx.setLineDash([4, 4]);
                ctx.strokeRect(b.minX - 6, b.minY - 6, (b.maxX - b.minX) + 12, (b.maxY - b.minY) + 12);
            }
            ctx.restore();
        }

        Process {
            id: loadNotesProc
            command: ["bash", "-c", "cat \"$HOME/.config/aphelio/notes.json\" 2>/dev/null || true"]
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const txt = text.trim();
                        if (!txt.startsWith("[")) return;
                        const arr = JSON.parse(txt);
                        if (Array.isArray(arr)) {
                            notesModel.clear();
                            for (let i = 0; i < arr.length; i++) {
                                if (typeof arr[i] === "string" && arr[i].length > 0) {
                                    notesModel.append({ noteText: arr[i] });
                                }
                            }
                        }
                    } catch (e) {}
                }
            }
        }

        Component.onCompleted: loadNotesProc.running = true

        Rectangle {
            id: leftDrawerBody
            anchors.fill: parent
            radius: Theme.radiusPanel
            color: Theme.panelBg
            border.width: 1
            border.color: Theme.borderSubtle
            opacity: Theme.leftDrawerOpen ? 1.0 : 0.0
            scale: Theme.leftDrawerOpen ? 1.0 : 0.96
            transform: Translate {
                x: Theme.leftDrawerOpen ? 0 : -28
                Behavior on x {
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }
            }

            Behavior on opacity {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }

            Column {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // Header: Tabs Pizarra / Notas + Expandir + Cerrar
                Item {
                    width: parent.width
                    height: 34

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "draw", label: "󰏘  Pizarra" },
                                { id: "notes", label: "󰎞  Notas" },
                                { id: "widgets", label: "󰕮  Widgets" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool act: Theme.leftDrawerTab === modelData.id
                                height: 30
                                width: tabLbl.implicitWidth + 24
                                radius: 15
                                color: act ? Theme.accent : Qt.rgba(1, 1, 1, 0.07)
                                Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                Text {
                                    id: tabLbl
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
                                    onClicked: {
                                        Theme.leftDrawerTab = modelData.id;
                                        if (modelData.id === "widgets") Theme.widgetEditMode = true;
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            color: expHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                            Text {
                                anchors.centerIn: parent
                                text: leftDrawerWin.expanded ? "󰊔" : "󰊓"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 14
                            }
                            HoverHandler { id: expHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: leftDrawerWin.expanded = !leftDrawerWin.expanded
                            }
                        }

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            color: clsHov.hovered ? Qt.rgba(244 / 255, 63 / 255, 94 / 255, 0.35) : Qt.rgba(1, 1, 1, 0.08)
                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 13
                            }
                            HoverHandler { id: clsHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Theme.leftDrawerOpen = false
                            }
                        }
                    }
                }

                // Pizarra Profesional
                Column {
                    visible: Theme.leftDrawerTab === "draw"
                    width: parent.width
                    height: parent.height - 46
                    spacing: 10

                    // Barra 1: Herramientas de dibujo + acciones
                    Rectangle {
                        width: parent.width
                        height: 40
                        radius: 14
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Repeater {
                                model: [
                                    { id: "pen",        glyph: "󰏫", tip: "Pluma" },
                                    { id: "fineliner",  glyph: "󰛐", tip: "Punta fina" },
                                    { id: "brush",      glyph: "󰃣", tip: "Pincel" },
                                    { id: "marker",     glyph: "󰸱", tip: "Resaltador" },
                                    { id: "line",       glyph: "󰕞", tip: "Línea" },
                                    { id: "rect",       glyph: "󰝤", tip: "Rectángulo" },
                                    { id: "circle",     glyph: "󰝦", tip: "Círculo" },
                                    { id: "arrow",      glyph: "󰁔", tip: "Flecha" },
                                    { id: "select",     glyph: "󰇀", tip: "Seleccionar / Mover" },
                                    { id: "eraser",     glyph: "󰇾", tip: "Borrador trazo" },
                                    { id: "eraser_obj", glyph: "󰩺", tip: "Borrar objeto" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isSel: leftDrawerWin.drawTool === modelData.id
                                    width: 26
                                    height: 26
                                    radius: 8
                                    color: isSel ? Theme.accent : (tHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent")
                                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.glyph
                                        color: isSel ? "#090d16" : Theme.textPrimary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 14
                                    }
                                    HoverHandler { id: tHov }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: leftDrawerWin.drawTool = modelData.id
                                    }
                                }
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            // Cuadrícula toggle
                            Rectangle {
                                width: 28
                                height: 28
                                radius: 10
                                color: leftDrawerWin.showGrid ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰋁"
                                    color: leftDrawerWin.showGrid ? Theme.accentLight : Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 13
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        leftDrawerWin.showGrid = !leftDrawerWin.showGrid;
                                        wbGrid.requestPaint();
                                    }
                                }
                            }

                            // Deshacer
                            Rectangle {
                                width: 28
                                height: 28
                                radius: 10
                                color: undoHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰕌"
                                    color: leftDrawerWin.strokes.length > 0 ? Theme.textPrimary : Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 14
                                }
                                HoverHandler { id: undoHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (leftDrawerWin.strokes.length > 0) {
                                            leftDrawerWin.strokes.pop();
                                            wbCanvas.requestPaint();
                                        }
                                    }
                                }
                            }

                            // Guardar PNG
                            Rectangle {
                                width: 28
                                height: 28
                                radius: 10
                                color: savHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰆓"
                                    color: Theme.accentLight
                                    font.family: Theme.fontMono
                                    font.pixelSize: 14
                                }
                                HoverHandler { id: savHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const d = new Date();
                                        const stamp = d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0") + "_" + String(d.getHours()).padStart(2, "0") + String(d.getMinutes()).padStart(2, "0") + String(d.getSeconds()).padStart(2, "0");
                                        const path = "/home/" + (Quickshell.env("USER") || "aphelio") + "/Imágenes/Pizarra_" + stamp + ".png";
                                        Quickshell.execDetached(["mkdir", "-p", "/home/" + (Quickshell.env("USER") || "aphelio") + "/Imágenes"]);
                                        wbCanvas.save(path);
                                        Theme.notify("Pizarra guardada", "Exportada a PNG", path);
                                    }
                                }
                            }

                            // Limpiar
                            Rectangle {
                                width: 28
                                height: 28
                                radius: 10
                                color: clnHov.hovered ? Qt.rgba(244 / 255, 63 / 255, 94 / 255, 0.28) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰃢"
                                    color: "#fda4af"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 14
                                }
                                HoverHandler { id: clnHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        leftDrawerWin.strokes = [];
                                        wbCanvas.requestPaint();
                                    }
                                }
                            }
                        }
                    }

                    // Barra 2: Colores + Grosor de trazo
                    Item {
                        width: parent.width
                        height: 28

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            Repeater {
                                model: [Theme.accent.toString(), "#38bdf8", "#f43f5e", "#34d399", "#facc15", "#a855f7", "#ffffff"]
                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool selCol: leftDrawerWin.drawColor.toString() === Qt.color(modelData).toString()
                                    width: selCol ? 22 : 18
                                    height: selCol ? 22 : 18
                                    radius: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: modelData
                                    border.width: selCol ? 2 : 1
                                    border.color: selCol ? "#ffffff" : Qt.rgba(1, 1, 1, 0.35)
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            leftDrawerWin.drawColor = modelData;
                                            if (leftDrawerWin.drawTool === "eraser") leftDrawerWin.drawTool = "pen";
                                        }
                                    }
                                }
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            readonly property bool isEraserMode: leftDrawerWin.drawTool === "eraser" || leftDrawerWin.drawTool === "eraser_obj"

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: parent.isEraserMode ? "Borrador:" : "Punta:"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                            }

                            Repeater {
                                model: (leftDrawerWin.drawTool === "eraser" || leftDrawerWin.drawTool === "eraser_obj")
                                    ? [ { sz: 10, label: "S" }, { sz: 18, label: "M" }, { sz: 28, label: "L" }, { sz: 42, label: "XL" } ]
                                    : [ { sz: 1, label: "XS" }, { sz: 2, label: "S" }, { sz: 4, label: "M" }, { sz: 8, label: "L" }, { sz: 14, label: "XL" } ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isEr: leftDrawerWin.drawTool === "eraser" || leftDrawerWin.drawTool === "eraser_obj"
                                    readonly property bool selSz: isEr ? (leftDrawerWin.eraserSize === modelData.sz) : (leftDrawerWin.strokeSize === modelData.sz)
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: selSz ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: selSz ? "#090d16" : Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (isEr) leftDrawerWin.eraserSize = modelData.sz;
                                            else leftDrawerWin.strokeSize = modelData.sz;
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Lienzo con cuadrícula de puntos sutil
                    Rectangle {
                        width: parent.width
                        height: parent.height - 88
                        radius: 18
                        color: Qt.rgba(6 / 255, 9 / 255, 16 / 255, 0.72)
                        border.width: 1
                        border.color: Theme.borderSubtle
                        clip: true

                        Canvas {
                            id: wbGrid
                            anchors.fill: parent
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                if (!leftDrawerWin.showGrid) return;
                                ctx.fillStyle = "rgba(255,255,255,0.09)";
                                const step = 22;
                                for (let y = 14; y < height; y += step) {
                                    for (let x = 14; x < width; x += step) {
                                        ctx.fillRect(x, y, 1.5, 1.5);
                                    }
                                }
                            }
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                        }

                        Canvas {
                            id: wbCanvas
                            anchors.fill: parent
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                for (let s = 0; s < leftDrawerWin.strokes.length; s++) {
                                    leftDrawerWin.drawStrokeItem(ctx, leftDrawerWin.strokes[s], s === leftDrawerWin.selectedStrokeIdx && leftDrawerWin.drawTool === "select");
                                }
                                if (leftDrawerWin.activeStroke) {
                                    leftDrawerWin.drawStrokeItem(ctx, leftDrawerWin.activeStroke, false);
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: leftDrawerWin.drawTool === "select" ? Qt.OpenHandCursor : Qt.CrossCursor
                            onPressed: function(m) {
                                const t = leftDrawerWin.drawTool;
                                if (t === "select") {
                                    const idx = leftDrawerWin.hitTestStroke(m.x, m.y);
                                    leftDrawerWin.selectedStrokeIdx = idx;
                                    leftDrawerWin.selDragX = m.x;
                                    leftDrawerWin.selDragY = m.y;
                                    wbCanvas.requestPaint();
                                    return;
                                }
                                if (t === "eraser_obj") {
                                    const idx = leftDrawerWin.hitTestStroke(m.x, m.y);
                                    if (idx >= 0) {
                                        leftDrawerWin.strokes.splice(idx, 1);
                                        leftDrawerWin.selectedStrokeIdx = -1;
                                        wbCanvas.requestPaint();
                                    }
                                    return;
                                }
                                leftDrawerWin.selectedStrokeIdx = -1;
                                const isFree = (t === "pen" || t === "fineliner" || t === "brush" || t === "marker" || t === "eraser");
                                const sz = (t === "eraser") ? leftDrawerWin.eraserSize : leftDrawerWin.strokeSize;
                                if (isFree) {
                                    leftDrawerWin.activeStroke = {
                                        tool: t,
                                        col: leftDrawerWin.drawColor.toString(),
                                        size: sz,
                                        pts: [{ x: m.x, y: m.y }]
                                    };
                                } else {
                                    leftDrawerWin.activeStroke = {
                                        tool: t,
                                        col: leftDrawerWin.drawColor.toString(),
                                        size: sz,
                                        x1: m.x, y1: m.y, x2: m.x, y2: m.y
                                    };
                                }
                                wbCanvas.requestPaint();
                            }
                            onPositionChanged: function(m) {
                                if (!pressed) return;
                                const t = leftDrawerWin.drawTool;
                                if (t === "select") {
                                    const idx = leftDrawerWin.selectedStrokeIdx;
                                    if (idx >= 0 && idx < leftDrawerWin.strokes.length) {
                                        const dx = m.x - leftDrawerWin.selDragX;
                                        const dy = m.y - leftDrawerWin.selDragY;
                                        leftDrawerWin.selDragX = m.x;
                                        leftDrawerWin.selDragY = m.y;
                                        const st = leftDrawerWin.strokes[idx];
                                        if (st.pts) {
                                            for (let k = 0; k < st.pts.length; k++) {
                                                st.pts[k].x += dx;
                                                st.pts[k].y += dy;
                                            }
                                        } else {
                                            st.x1 += dx; st.x2 += dx;
                                            st.y1 += dy; st.y2 += dy;
                                        }
                                        wbCanvas.requestPaint();
                                    }
                                    return;
                                }
                                if (t === "eraser_obj") {
                                    const idx = leftDrawerWin.hitTestStroke(m.x, m.y);
                                    if (idx >= 0) {
                                        leftDrawerWin.strokes.splice(idx, 1);
                                        wbCanvas.requestPaint();
                                    }
                                    return;
                                }
                                if (!leftDrawerWin.activeStroke) return;
                                const st = leftDrawerWin.activeStroke;
                                if (st.tool === "pen" || st.tool === "fineliner" || st.tool === "brush" || st.tool === "marker" || st.tool === "eraser") {
                                    st.pts.push({ x: m.x, y: m.y });
                                } else {
                                    st.x2 = m.x;
                                    st.y2 = m.y;
                                }
                                wbCanvas.requestPaint();
                            }
                            onReleased: {
                                if (leftDrawerWin.activeStroke) {
                                    leftDrawerWin.strokes.push(leftDrawerWin.activeStroke);
                                    leftDrawerWin.activeStroke = null;
                                    wbCanvas.requestPaint();
                                }
                            }
                        }
                    }
                }

                // Notas rápidas Pro
                Column {
                    visible: Theme.leftDrawerTab === "notes"
                    width: parent.width
                    height: parent.height - 46
                    spacing: 10

                    Row {
                        width: parent.width
                        spacing: 6

                        Rectangle {
                            width: parent.width - 42
                            height: 36
                            radius: 12
                            color: Qt.rgba(1, 1, 1, 0.06)
                            border.width: 1
                            border.color: noteInput.activeFocus ? Theme.accent : Theme.borderSubtle

                            TextInput {
                                id: noteInput
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                verticalAlignment: Text.AlignVCenter
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                clip: true
                                onAccepted: addNoteBtn.addCurrentNote()

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Escribe una nota rápida y presiona Enter..."
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    visible: noteInput.text.length === 0
                                }
                            }
                        }

                        Rectangle {
                            id: addNoteBtn
                            width: 36
                            height: 36
                            radius: 12
                            color: Theme.accent

                            function addCurrentNote() {
                                const t = noteInput.text.trim();
                                if (t.length > 0) {
                                    notesModel.insert(0, { noteText: t });
                                    noteInput.text = "";
                                    leftDrawerWin.saveNotes();
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: "#090d16"
                                font.pixelSize: 18
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: addNoteBtn.addCurrentNote()
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: 20

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: notesModel.count + (notesModel.count === 1 ? " nota guardada" : " notas guardadas")
                            color: Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Clic en nota para copiar"
                            color: Theme.accentLight
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                        }
                    }

                    ListView {
                        width: parent.width
                        height: parent.height - 76
                        model: notesModel
                        spacing: 8
                        clip: true

                        delegate: Rectangle {
                            required property string noteText
                            required property int index
                            width: ListView.view.width
                            height: Math.max(40, nTxt.implicitHeight + 18)
                            radius: 14
                            color: noteCardHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : Theme.cardBg
                            border.width: 1
                            border.color: noteCardHov.hovered ? Theme.accent : Theme.borderSubtle

                            HoverHandler { id: noteCardHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["wl-copy", noteText]);
                                    Theme.notify("Notas", "Copiado al portapapeles", noteText);
                                }
                            }

                            Text {
                                id: nTxt
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.right: delNote.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: noteText
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                            }

                            Rectangle {
                                id: delNote
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                radius: 11
                                color: delHov.hovered ? Qt.rgba(244 / 255, 63 / 255, 94 / 255, 0.25) : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    color: delHov.hovered ? "#fda4af" : Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                }
                                HoverHandler { id: delHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        notesModel.remove(index);
                                        leftDrawerWin.saveNotes();
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. PESTAÑA WIDGETS (estilo Clavis — sacar al escritorio y posicionar rápido)
                Flickable {
                    visible: Theme.leftDrawerTab === "widgets"
                    width: parent.width
                    height: parent.height - 46
                    contentWidth: width
                    contentHeight: widCol.implicitHeight + 12
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: widCol
                        width: parent.width
                        spacing: 12

                        // Barra de Modo Edición (Activar / Actualizar y Guardar)
                        Rectangle {
                            width: parent.width
                            height: 46
                            radius: 14
                            color: Theme.widgetEditMode ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.06)
                            border.width: 1
                            border.color: Theme.widgetEditMode ? Theme.accent : Theme.borderSubtle

                            Row {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 134
                                    text: Theme.widgetEditMode ? "Modo Edición activo: mueve y ancha en el escritorio" : "Widgets bloqueados en el escritorio"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    font.bold: true
                                    wrapMode: Text.Wrap
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 124
                                    height: 30
                                    radius: 10
                                    color: Theme.widgetEditMode ? "#34d399" : Theme.accent
                                    Text {
                                        anchors.centerIn: parent
                                        text: Theme.widgetEditMode ? "󰄬  Actualizar" : "󰏫  Editar"
                                        color: "#090d16"
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Theme.widgetEditMode = !Theme.widgetEditMode;
                                            if (!Theme.widgetEditMode) {
                                                Theme.leftDrawerOpen = false;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            text: "Arrastra cualquier chip al escritorio (o toca \"Sacar\"):"
                            color: Theme.textMuted
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            width: parent.width
                        }

                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: [
                                    { id: "clock",     label: "󰥔 Reloj" },
                                    { id: "weather",   label: "󰖐 Clima" },
                                    { id: "media",     label: "󰎈 Música" },
                                    { id: "notes",     label: "󰎞 Post-It" },
                                    { id: "gallery",    label: "󰋩 Galería" },
                                    { id: "visualizer", label: "󰝚 Ondas Audio" },
                                    { id: "circlevis",  label: "󰎈 Ondas Circulares" },
                                    { id: "apheliodisc",label: "󰀻 Órbita Aphelio" },
                                    { id: "todo",       label: "󰄲 To-Do" },
                                    { id: "timeprog",   label: "󰥔 Progreso" },
                                    { id: "gauge",      label: "󰓅 Medidor CPU" },
                                    { id: "weatherpill",label: "󰖔 Clima M3" },
                                    { id: "orb",        label: "󰓅 Orbe CPU" },
                                    { id: "compass",    label: "󰆋 Radar" },
                                    { id: "quote",      label: "󰗈 Frase Zen" },
                                    { id: "telemetry",  label: "󰍛 CPU/RAM" },
                                    { id: "date",      label: "󰃭 Fecha" },
                                    { id: "calendar",  label: "󰃮 Calendario" },
                                    { id: "network",   label: "󰤨 Red" },
                                    { id: "audio",     label: "󰕾 Audio" },
                                    { id: "gpu",       label: "󰢮 GPU" },
                                    { id: "shortcuts", label: "󰀻 Accesos" },
                                    { id: "game",      label: "󰊗 Juego" },
                                    { id: "pomodoro",  label: "󱎫 Pomodoro" }
                                ]
                                delegate: Rectangle {
                                    id: dragChip
                                    required property var modelData
                                    height: 26
                                    width: dChipLbl.implicitWidth + 16
                                    radius: 13
                                    color: dChipHov.hovered ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.07)
                                    border.width: 1
                                    border.color: dChipHov.hovered ? Theme.accent : Theme.borderSubtle
                                    Text {
                                        id: dChipLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    HoverHandler { id: dChipHov }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.OpenHandCursor
                                        onPressed: function(mouse) {
                                            if (!Theme.widgetEditMode) Theme.widgetEditMode = true;
                                            const gp = dragChip.mapToItem(null, mouse.x, mouse.y);
                                            Theme.draggingWidgetId = dragChip.modelData.id;
                                            Theme.draggingWidgetX = gp.x + 14;
                                            Theme.draggingWidgetY = gp.y + 60;
                                        }
                                        onPositionChanged: function(mouse) {
                                            if (Theme.draggingWidgetId === dragChip.modelData.id) {
                                                const gp = dragChip.mapToItem(null, mouse.x, mouse.y);
                                                Theme.draggingWidgetX = gp.x + 14;
                                                Theme.draggingWidgetY = gp.y + 60;
                                            }
                                        }
                                        onReleased: function(mouse) {
                                            if (Theme.draggingWidgetId === dragChip.modelData.id) {
                                                const gp = dragChip.mapToItem(null, mouse.x, mouse.y);
                                                Theme.widgetDroppedFromDock(dragChip.modelData.id, gp.x + 14, gp.y + 60);
                                                Theme.draggingWidgetId = "";
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Grid Bento 2x2 de Widgets en vivo
                        Grid {
                            width: parent.width
                            columns: 2
                            columnSpacing: 10
                            rowSpacing: 10

                            // Widget 1: Reloj & Fecha
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 144
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetClockPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 6

                                    Row {
                                        width: parent.width
                                        spacing: 6
                                        Text { text: "󰥔"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 }
                                        Text { text: "Reloj & Fecha"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                                    }

                                    Text {
                                        text: Qt.formatTime(new Date(), "hh:mm")
                                        color: Theme.accentLight
                                        font.family: Theme.fontSans
                                        font.pixelSize: 28
                                        font.bold: true
                                    }
                                    Text {
                                        text: Qt.formatDate(new Date(), "ddd d MMM")
                                        color: Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 11
                                    }

                                    Item { width: 1; height: 4 }

                                    Rectangle {
                                        width: parent.width
                                        height: 28
                                        radius: 10
                                        color: Theme.widgetClockPinned ? Theme.accent : (wClkHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.widgetClockPinned ? "󰐃  En escritorio" : "󰏌  Sacar"
                                            color: Theme.widgetClockPinned ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        HoverHandler { id: wClkHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.widgetClockPinned = !Theme.widgetClockPinned;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            // Widget 2: CPU / RAM / Energía
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 144
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetTelemetryPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 6

                                    Row {
                                        width: parent.width
                                        spacing: 6
                                        Text { text: "󰍛"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 }
                                        Text { text: "Sistema"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                                    }

                                    Row {
                                        spacing: 10
                                        Column {
                                            Text { text: "CPU"; color: Theme.textMuted; font.pixelSize: 9; font.bold: true }
                                            Text { text: Theme.cpuPct + "%"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 16; font.bold: true }
                                        }
                                        Column {
                                            Text { text: "RAM"; color: Theme.textMuted; font.pixelSize: 9; font.bold: true }
                                            Text { text: Theme.ramPct + "%"; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 16; font.bold: true }
                                        }
                                    }
                                    Text {
                                        text: "RAM: " + Theme.ramUsed + " • " + Theme.batteryPct
                                        color: Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 10
                                    }

                                    Item { width: 1; height: 4 }

                                    Rectangle {
                                        width: parent.width
                                        height: 28
                                        radius: 10
                                        color: Theme.widgetTelemetryPinned ? Theme.accent : (wTelHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.widgetTelemetryPinned ? "󰐃  En escritorio" : "󰏌  Sacar"
                                            color: Theme.widgetTelemetryPinned ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        HoverHandler { id: wTelHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.widgetTelemetryPinned = !Theme.widgetTelemetryPinned;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            // Widget 3: Clima & Térmica
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 144
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetWeatherPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 6

                                    Row {
                                        width: parent.width
                                        spacing: 6
                                        Text { text: "󰖐"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 }
                                        Text { text: "Clima"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                                    }

                                    Text {
                                        text: Theme.tempStr
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 26
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Wayland • Sensores"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                    }

                                    Item { width: 1; height: 4 }

                                    Rectangle {
                                        width: parent.width
                                        height: 28
                                        radius: 10
                                        color: Theme.widgetWeatherPinned ? Theme.accent : (wWeaHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.widgetWeatherPinned ? "󰐃  En escritorio" : "󰏌  Sacar"
                                            color: Theme.widgetWeatherPinned ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        HoverHandler { id: wWeaHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.widgetWeatherPinned = !Theme.widgetWeatherPinned;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            // Widget 4: Música MPRIS
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 144
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetMediaPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 6

                                    Row {
                                        width: parent.width
                                        spacing: 6
                                        Text { text: "󰎈"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 }
                                        Text { text: "Música"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                                    }

                                    Text {
                                        text: "MPRIS Live"
                                        color: Theme.accentLight
                                        font.family: Theme.fontSans
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    Text {
                                        text: "Controles flotantes"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                    }

                                    Item { width: 1; height: 18 }

                                    Rectangle {
                                        width: parent.width
                                        height: 28
                                        radius: 10
                                        color: Theme.widgetMediaPinned ? Theme.accent : (wMedHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text {
                                            anchors.centerIn: parent
                                            text: Theme.widgetMediaPinned ? "󰐃  En escritorio" : "󰏌  Sacar"
                                            color: Theme.widgetMediaPinned ? "#090d16" : Theme.textPrimary
                                            font.family: Theme.fontSans
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                        HoverHandler { id: wMedHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.widgetMediaPinned = !Theme.widgetMediaPinned;
                                                Theme.settingsChanged();
                                            }
                                        }
                                    }
                                }
                            }

                            // Widget 5: Fecha M3
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 124
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetDatePinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󰃭"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Fecha M3"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: Qt.formatDate(new Date(), "dd MMM"); color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 22; font.bold: true }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetDatePinned ? Theme.accent : (wDtHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text { anchors.centerIn: parent; text: Theme.widgetDatePinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetDatePinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wDtHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetDatePinned = !Theme.widgetDatePinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }

                            // Widget 6: Calendario
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 124
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetCalendarPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󰸗"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Calendario"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Mes actual"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true }
                                    Item { width: 1; height: 6 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetCalendarPinned ? Theme.accent : (wCalHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text { anchors.centerIn: parent; text: Theme.widgetCalendarPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetCalendarPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wCalHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetCalendarPinned = !Theme.widgetCalendarPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }

                            // Widget 7: Red & WiFi
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 124
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetNetworkPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󰖩"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Red & WiFi"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { width: parent.width; elide: Text.ElideRight; text: Theme.wifiSsid || "Conectado"; color: "#34d399"; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true }
                                    Item { width: 1; height: 6 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetNetworkPinned ? Theme.accent : (wNetHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text { anchors.centerIn: parent; text: Theme.widgetNetworkPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetNetworkPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wNetHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetNetworkPinned = !Theme.widgetNetworkPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }

                            // Widget 8: Audio & Brillo
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 124
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetAudioPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󰕾"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Audio & Brillo"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Vol " + Theme.volumePct + "% • " + Theme.brightnessPct + "%"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                                    Item { width: 1; height: 6 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetAudioPinned ? Theme.accent : (wAudHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                Text { anchors.centerIn: parent; text: Theme.widgetAudioPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetAudioPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wAudHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetAudioPinned = !Theme.widgetAudioPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }

                            // Widget 10: GPU & Térmica
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 124
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetGpuPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󰢮"; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "GPU & Térmica"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "GPU " + Theme.gpuPct + "% • " + Theme.tempStr; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                                    Item { width: 1; height: 6 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetGpuPinned ? Theme.accent : (wGpuHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text { anchors.centerIn: parent; text: Theme.widgetGpuPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetGpuPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wGpuHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetGpuPinned = !Theme.widgetGpuPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }

                            // Widget 11: Accesos Aphelio
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 124
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetShortcutsPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󱓞"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Accesos"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Store, Doctor, Connect"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                                    Item { width: 1; height: 6 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetShortcutsPinned ? Theme.accent : (wShHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text { anchors.centerIn: parent; text: Theme.widgetShortcutsPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetShortcutsPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wShHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetShortcutsPinned = !Theme.widgetShortcutsPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }

                            // Widget 12: Modo Juego
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 124
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetGamePinned ? "#34d399" : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󰊗"; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Modo Juego"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: Theme.gameModeActive ? "Activo ahora" : "Boost CPU/GPU"; color: Theme.gameModeActive ? "#34d399" : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                                    Item { width: 1; height: 6 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetGamePinned ? Theme.accent : (wGmHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text { anchors.centerIn: parent; text: Theme.widgetGamePinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetGamePinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wGmHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetGamePinned = !Theme.widgetGamePinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }

                            // Widget 13: Pomodoro 25:00
                            Rectangle {
                                width: (widCol.width - 10) / 2
                                height: 124
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetPomodoroPinned ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󱎫"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Pomodoro"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Temporizador 25:00"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                                    Item { width: 1; height: 6 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetPomodoroPinned ? Theme.accent : (wPmHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text { anchors.centerIn: parent; text: Theme.widgetPomodoroPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetPomodoroPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wPmHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetPomodoroPinned = !Theme.widgetPomodoroPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }
                        }

                        // Widget 9: Notas en Escritorio (ancho completo)
                        Rectangle {
                            width: widCol.width
                                height: 94
                                radius: 18
                                color: Theme.cardBg
                                border.width: 1
                                border.color: Theme.widgetNotesPinned ? Theme.accent : Theme.borderSubtle

                                Row {
                                    anchors.fill: parent; anchors.margins: 14; spacing: 12
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 132
                                        spacing: 4
                                        Row { spacing: 6; Text { text: "󰎞"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Notas Rápidas"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                        Text { text: "Muestra tus notas en el escritorio"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                    }
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 118; height: 32; radius: 12
                                        color: Theme.widgetNotesPinned ? Theme.accent : (wNotHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                        Text { anchors.centerIn: parent; text: Theme.widgetNotesPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetNotesPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        HoverHandler { id: wNotHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetNotesPinned = !Theme.widgetNotesPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }

                        // Widget 10: Galería Polaroid Apilada (ancho completo)
                        Rectangle {
                            width: widCol.width
                            height: 94
                            radius: 18
                            color: Theme.cardBg
                            border.width: 1
                            border.color: Theme.widgetGalleryPinned ? Theme.accent : Theme.borderSubtle

                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 132
                                    spacing: 4
                                    Row { spacing: 6; Text { text: "󰋩"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Galería Polaroid"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Pila interactiva con tus fotos y fondos"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 108; height: 30; radius: 12
                                    color: Theme.widgetGalleryPinned ? Theme.accent : (wGalHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                    Text { anchors.centerIn: parent; text: Theme.widgetGalleryPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetGalleryPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    HoverHandler { id: wGalHov }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetGalleryPinned = !Theme.widgetGalleryPinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Widget 11: Ondas de Audio Transparente (Cava-style)
                        Rectangle {
                            width: widCol.width; height: 84; radius: 18; color: Theme.cardBg; border.width: 1
                            border.color: Theme.widgetVisualizerPinned ? Theme.accent : Theme.borderSubtle
                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; spacing: 4
                                    Row { spacing: 6; Text { text: "󰝚"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Ondas de Audio"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Espectro transparente sin caja (28 barras)"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; width: 108; height: 30; radius: 12
                                    color: Theme.widgetVisualizerPinned ? Theme.accent : (wVisHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
                                    Text { anchors.centerIn: parent; text: Theme.widgetVisualizerPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetVisualizerPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    HoverHandler { id: wVisHov }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetVisualizerPinned = !Theme.widgetVisualizerPinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Widget 12: Orbe Circular CPU/RAM + Radar Cósmico + Frase Zen
                        Grid {
                            width: widCol.width; columns: 2; columnSpacing: 10; rowSpacing: 10
                            Rectangle {
                                width: (widCol.width - 10) / 2; height: 114; radius: 18; color: Theme.cardBg; border.width: 1
                                border.color: Theme.widgetOrbPinned ? Theme.accent : Theme.borderSubtle
                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󰓅"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Orbe Circular"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Aros CPU y RAM 100% redondo"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 10 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetOrbPinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                        Text { anchors.centerIn: parent; text: Theme.widgetOrbPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetOrbPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetOrbPinned = !Theme.widgetOrbPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }
                            Rectangle {
                                width: (widCol.width - 10) / 2; height: 114; radius: 18; color: Theme.cardBg; border.width: 1
                                border.color: Theme.widgetCompassPinned ? Theme.accent : Theme.borderSubtle
                                Column {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 6
                                    Row { spacing: 6; Text { text: "󰆋"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Radar Cósmico"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Esfera orbital con temp y WS"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 10 }
                                    Rectangle {
                                        width: parent.width; height: 28; radius: 10
                                        color: Theme.widgetCompassPinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                        Text { anchors.centerIn: parent; text: Theme.widgetCompassPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetCompassPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetCompassPinned = !Theme.widgetCompassPinned; Theme.settingsChanged(); } }
                                    }
                                }
                            }
                        }

                        // Widget 13: Frase Zen Sin Caja
                        Rectangle {
                            width: widCol.width; height: 84; radius: 18; color: Theme.cardBg; border.width: 1
                            border.color: Theme.widgetQuotePinned ? Theme.accent : Theme.borderSubtle
                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; spacing: 4
                                    Row { spacing: 6; Text { text: "󰗈"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Frase Zen"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Tipografía flotante sin fondo"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; width: 108; height: 30; radius: 12
                                    color: Theme.widgetQuotePinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text { anchors.centerIn: parent; text: Theme.widgetQuotePinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetQuotePinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetQuotePinned = !Theme.widgetQuotePinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Widget 14: Lista To-Do Interactiva
                        Rectangle {
                            width: widCol.width; height: 84; radius: 18; color: Theme.cardBg; border.width: 1
                            border.color: Theme.widgetTodoPinned ? Theme.accent : Theme.borderSubtle
                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; spacing: 4
                                    Row { spacing: 6; Text { text: "󰄲"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Lista To-Do"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Tareas interactivas en escritorio"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; width: 108; height: 30; radius: 12
                                    color: Theme.widgetTodoPinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text { anchors.centerIn: parent; text: Theme.widgetTodoPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetTodoPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetTodoPinned = !Theme.widgetTodoPinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Widget 15: Progreso Día / Semana / Mes / Año
                        Rectangle {
                            width: widCol.width; height: 84; radius: 18; color: Theme.cardBg; border.width: 1
                            border.color: Theme.widgetTimeProgPinned ? Theme.accent : Theme.borderSubtle
                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; spacing: 4
                                    Row { spacing: 6; Text { text: "󰥔"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Progreso Tiempo"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Barras Día, Semana, Mes y Año"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; width: 108; height: 30; radius: 12
                                    color: Theme.widgetTimeProgPinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text { anchors.centerIn: parent; text: Theme.widgetTimeProgPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetTimeProgPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetTimeProgPinned = !Theme.widgetTimeProgPinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Widget 16: Medidor Circular CPU / RAM
                        Rectangle {
                            width: widCol.width; height: 84; radius: 18; color: Theme.cardBg; border.width: 1
                            border.color: Theme.widgetGaugePinned ? Theme.accent : Theme.borderSubtle
                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; spacing: 4
                                    Row { spacing: 6; Text { text: "󰓅"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Medidor Circular"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Arco Material 3 de CPU en vivo"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; width: 108; height: 30; radius: 12
                                    color: Theme.widgetGaugePinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text { anchors.centerIn: parent; text: Theme.widgetGaugePinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetGaugePinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetGaugePinned = !Theme.widgetGaugePinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Widget 17: Cápsula Clima Inclinada M3
                        Rectangle {
                            width: widCol.width; height: 84; radius: 18; color: Theme.cardBg; border.width: 1
                            border.color: Theme.widgetWeatherPillPinned ? Theme.accent : Theme.borderSubtle
                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; spacing: 4
                                    Row { spacing: 6; Text { text: "󰖔"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Cápsula Clima"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Píldora orgánica inclinada M3"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; width: 108; height: 30; radius: 12
                                    color: Theme.widgetWeatherPillPinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text { anchors.centerIn: parent; text: Theme.widgetWeatherPillPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetWeatherPillPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetWeatherPillPinned = !Theme.widgetWeatherPillPinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Widget 18: Ondas de Audio Circulares
                        Rectangle {
                            width: widCol.width; height: 84; radius: 18; color: Theme.cardBg; border.width: 1
                            border.color: Theme.widgetCircleVisPinned ? Theme.accent : Theme.borderSubtle
                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; spacing: 4
                                    Row { spacing: 6; Text { text: "󰎈"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Ondas Circulares"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Espectro radial en vivo"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; width: 108; height: 30; radius: 12
                                    color: Theme.widgetCircleVisPinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text { anchors.centerIn: parent; text: Theme.widgetCircleVisPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetCircleVisPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetCircleVisPinned = !Theme.widgetCircleVisPinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Widget 19: Órbita Aphelio Music (Planeta girando + órbita espectro)
                        Rectangle {
                            width: widCol.width; height: 84; radius: 18; color: Theme.cardBg; border.width: 1
                            border.color: Theme.widgetAphelioDiscPinned ? Theme.accent : Theme.borderSubtle
                            Row {
                                anchors.fill: parent; anchors.margins: 14; spacing: 12
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter; width: parent.width - 132; spacing: 4
                                    Row { spacing: 6; Text { text: "󰀻"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14 } Text { text: "Órbita Aphelio"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true } }
                                    Text { text: "Planeta girando + órbita espectro"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter; width: 108; height: 30; radius: 12
                                    color: Theme.widgetAphelioDiscPinned ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text { anchors.centerIn: parent; text: Theme.widgetAphelioDiscPinned ? "󰐃  En escritorio" : "󰏌  Sacar"; color: Theme.widgetAphelioDiscPinned ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.widgetAphelioDiscPinned = !Theme.widgetAphelioDiscPinned; Theme.settingsChanged(); } }
                                }
                            }
                        }

                        // Posición rápida (estilo end4-pC)
                        Rectangle {
                            width: parent.width
                            height: 82
                            radius: 16
                            color: Qt.rgba(1, 1, 1, 0.05)
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Column {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                Text {
                                    text: "Posición rápida en escritorio"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                }

                                Row {
                                    spacing: 6
                                    Repeater {
                                        model: [
                                            { id: "reset", label: "Por defecto" },
                                            { id: "left",  label: "Todo Izq." },
                                            { id: "right", label: "Todo Der." }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: posChipLbl.implicitWidth + 18
                                            height: 28
                                            radius: 12
                                            color: posChipHov.hovered ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                            Text {
                                                id: posChipLbl
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: posChipHov.hovered ? "#090d16" : Theme.textPrimary
                                                font.family: Theme.fontSans
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                            HoverHandler { id: posChipHov }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.id === "reset") {
                                                        Theme.resetWidgetPositions();
                                                    } else if (modelData.id === "left") {
                                                        Theme.widgetClockX = 24; Theme.widgetClockY = 24;
                                                        Theme.widgetTelemetryX = 24; Theme.widgetTelemetryY = 270;
                                                        Theme.widgetWeatherX = 24; Theme.widgetWeatherY = 368;
                                                        Theme.widgetMediaX = 24; Theme.widgetMediaY = 474;
                                                        Theme.settingsChanged();
                                                    } else if (modelData.id === "right") {
                                                        Theme.widgetClockX = 1680; Theme.widgetClockY = 24;
                                                        Theme.widgetTelemetryX = 1590; Theme.widgetTelemetryY = 270;
                                                        Theme.widgetWeatherX = 1650; Theme.widgetWeatherY = 368;
                                                        Theme.widgetMediaX = 1590; Theme.widgetMediaY = 474;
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
            }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

FloatingWindow {
    id: shotWin

    visible: Theme.screenshotEditorOpen
    title: "Editor de Captura — Aphelio OS"
    implicitWidth: 960
    implicitHeight: 640
    minimumSize: Qt.size(720, 480)
    color: "transparent"

    property string tool: "pen" // pen | highlight | arrow | rect | circle
    property color strokeColor: "#f43f5e"
    property int strokeWidth: 4
    property var strokes: []
    property var activeStroke: null
    property string statusMsg: ""

    function undoStroke() {
        if (strokes.length === 0) return;
        const next = strokes.slice(0, strokes.length - 1);
        strokes = next;
        drawCanvas.requestPaint();
    }

    function clearStrokes() {
        strokes = [];
        activeStroke = null;
        drawCanvas.requestPaint();
    }

    function saveAndCopy(closeAfter) {
        const outPath = Theme.screenshotPath;
        if (!outPath) return;
        captureComposite.grabToImage(function(result) {
            if (result.saveToFile(outPath)) {
                const q = outPath.replace(/'/g, "'\\''");
                Quickshell.execDetached(["bash", "-c", "wl-copy < '" + q + "' 2>/dev/null || true"]);
                Theme.notify("Aphelio Captura", "Guardada y copiada", outPath.split("/").pop());
                shotWin.statusMsg = "Guardada y copiada al portapapeles";
                if (closeAfter) Theme.screenshotEditorOpen = false;
            }
        });
    }

    onVisibleChanged: {
        if (visible) {
            strokes = [];
            activeStroke = null;
            statusMsg = "";
            cardContainer.scale = 0.94;
            cardContainer.opacity = 0.0;
            enterAnim.restart();
            drawCanvas.requestPaint();
        }
    }

    ParallelAnimation {
        id: enterAnim
        NumberAnimation { target: cardContainer; property: "scale"; from: 0.94; to: 1.0; duration: 280; easing.type: Easing.OutCubic }
        NumberAnimation { target: cardContainer; property: "opacity"; from: 0.0; to: 1.0; duration: 240; easing.type: Easing.OutCubic }
    }

    Rectangle {
        id: cardContainer
        anchors.fill: parent
        radius: 22
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.borderSubtle

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Barra superior de herramientas
            Rectangle {
                width: parent.width
                height: 46
                radius: 14
                color: Qt.rgba(1, 1, 1, 0.04)
                border.width: 1
                border.color: Theme.borderSubtle

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "pen",       ico: "󰏫", label: "Lápiz" },
                                { id: "highlight", ico: "󰸱", label: "Resaltar" },
                                { id: "arrow",     ico: "󰁝", label: "Flecha" },
                                { id: "rect",      ico: "󰄮", label: "Caja" },
                                { id: "circle",    ico: "󰄰", label: "Círculo" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool act: shotWin.tool === modelData.id
                                height: 30
                                width: tlRow.implicitWidth + 16
                                radius: 10
                                color: act ? Theme.accentSoft : (tlHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                border.width: 1
                                border.color: act ? Theme.accent : "transparent"

                                Row {
                                    id: tlRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.ico; color: act ? Theme.accentLight : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: modelData.label; color: act ? Theme.textPrimary : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: act }
                                }
                                HoverHandler { id: tlHov }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shotWin.tool = modelData.id }
                            }
                        }

                        Rectangle { width: 1; height: 22; color: Theme.borderSubtle; anchors.verticalCenter: parent.verticalCenter }

                        // Colores
                        Repeater {
                            model: ["#f43f5e", "#fbbf24", "#34d399", "#38bdf8", "#a855f7", "#ffffff"]
                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool act: String(shotWin.strokeColor).toLowerCase() === modelData
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18; height: 18; radius: 9
                                color: modelData
                                border.width: act ? 2 : 0
                                border.color: "#090d16"
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shotWin.strokeColor = modelData }
                            }
                        }

                        Rectangle { width: 1; height: 22; color: Theme.borderSubtle; anchors.verticalCenter: parent.verticalCenter }

                        // Grosor
                        Repeater {
                            model: [3, 6, 12]
                            delegate: Rectangle {
                                required property int modelData
                                readonly property bool act: shotWin.strokeWidth === modelData
                                anchors.verticalCenter: parent.verticalCenter
                                width: 26; height: 26; radius: 13
                                color: act ? Theme.accentSoft : "transparent"
                                border.width: 1; border.color: act ? Theme.accent : "transparent"
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.max(4, modelData + 2); height: width; radius: width / 2
                                    color: Theme.textPrimary
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shotWin.strokeWidth = modelData }
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 78; height: 28; radius: 10
                            color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: Theme.borderSubtle
                            Text { anchors.centerIn: parent; text: "󰕌 Deshacer"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 10 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shotWin.undoStroke() }
                        }
                        Rectangle {
                            width: 64; height: 28; radius: 10
                            color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: Theme.borderSubtle
                            Text { anchors.centerIn: parent; text: "Limpiar"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 10 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shotWin.clearStrokes() }
                        }
                    }
                }
            }

            // Área de edición sobre la captura
            Rectangle {
                width: parent.width
                height: parent.height - 114
                radius: 16
                color: "#05070d"
                border.width: 1
                border.color: Theme.borderSubtle
                clip: true

                Item {
                    id: captureComposite
                    anchors.centerIn: parent
                    width: shotImg.paintedWidth > 0 ? shotImg.paintedWidth : parent.width
                    height: shotImg.paintedHeight > 0 ? shotImg.paintedHeight : parent.height

                    Image {
                        id: shotImg
                        anchors.fill: parent
                        source: Theme.screenshotPath ? ("file://" + Theme.screenshotPath) : ""
                        fillMode: Image.PreserveAspectFit
                        cache: false
                    }

                    Canvas {
                        id: drawCanvas
                        anchors.fill: parent

                        function paintStroke(ctx, s) {
                            if (!s) return;
                            ctx.save();
                            ctx.strokeStyle = s.color;
                            ctx.fillStyle = s.color;
                            ctx.lineWidth = s.width;
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";
                            if (s.type === "highlight") {
                                ctx.globalAlpha = 0.36;
                                ctx.lineWidth = s.width * 3.2;
                            }
                            if (s.type === "pen" || s.type === "highlight") {
                                if (!s.pts || s.pts.length < 2) { ctx.restore(); return; }
                                ctx.beginPath();
                                ctx.moveTo(s.pts[0].x, s.pts[0].y);
                                for (let i = 1; i < s.pts.length; i++) ctx.lineTo(s.pts[i].x, s.pts[i].y);
                                ctx.stroke();
                            } else if (s.type === "rect") {
                                ctx.strokeRect(s.x1, s.y1, s.x2 - s.x1, s.y2 - s.y1);
                            } else if (s.type === "circle") {
                                const cx = (s.x1 + s.x2) / 2;
                                const cy = (s.y1 + s.y2) / 2;
                                const rx = Math.abs(s.x2 - s.x1) / 2;
                                const ry = Math.abs(s.y2 - s.y1) / 2;
                                ctx.beginPath();
                                ctx.ellipse(cx - rx, cy - ry, rx * 2, ry * 2);
                                ctx.stroke();
                            } else if (s.type === "arrow") {
                                const dx = s.x2 - s.x1;
                                const dy = s.y2 - s.y1;
                                const ang = Math.atan2(dy, dx);
                                const head = Math.max(10, s.width * 3);
                                ctx.beginPath();
                                ctx.moveTo(s.x1, s.y1);
                                ctx.lineTo(s.x2, s.y2);
                                ctx.stroke();
                                ctx.beginPath();
                                ctx.moveTo(s.x2, s.y2);
                                ctx.lineTo(s.x2 - head * Math.cos(ang - Math.PI / 6), s.y2 - head * Math.sin(ang - Math.PI / 6));
                                ctx.lineTo(s.x2 - head * Math.cos(ang + Math.PI / 6), s.y2 - head * Math.sin(ang + Math.PI / 6));
                                ctx.closePath();
                                ctx.fill();
                            }
                            ctx.restore();
                        }

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);
                            for (let i = 0; i < shotWin.strokes.length; i++) paintStroke(ctx, shotWin.strokes[i]);
                            if (shotWin.activeStroke) paintStroke(ctx, shotWin.activeStroke);
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.CrossCursor
                            onPressed: function(m) {
                                if (shotWin.tool === "pen" || shotWin.tool === "highlight") {
                                    shotWin.activeStroke = {
                                        type: shotWin.tool,
                                        color: String(shotWin.strokeColor),
                                        width: shotWin.strokeWidth,
                                        pts: [{ x: m.x, y: m.y }]
                                    };
                                } else {
                                    shotWin.activeStroke = {
                                        type: shotWin.tool,
                                        color: String(shotWin.strokeColor),
                                        width: shotWin.strokeWidth,
                                        x1: m.x, y1: m.y, x2: m.x, y2: m.y
                                    };
                                }
                                drawCanvas.requestPaint();
                            }
                            onPositionChanged: function(m) {
                                if (!pressed || !shotWin.activeStroke) return;
                                if (shotWin.activeStroke.type === "pen" || shotWin.activeStroke.type === "highlight") {
                                    shotWin.activeStroke.pts.push({ x: m.x, y: m.y });
                                } else {
                                    shotWin.activeStroke.x2 = m.x;
                                    shotWin.activeStroke.y2 = m.y;
                                }
                                drawCanvas.requestPaint();
                            }
                            onReleased: {
                                if (!shotWin.activeStroke) return;
                                const list = shotWin.strokes.slice();
                                list.push(shotWin.activeStroke);
                                shotWin.strokes = list;
                                shotWin.activeStroke = null;
                                drawCanvas.requestPaint();
                            }
                        }
                    }
                }
            }

            // Pie de acciones
            Item {
                width: parent.width
                height: 36

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: shotWin.statusMsg.length > 0 ? shotWin.statusMsg : ("Archivo: " + (Theme.screenshotPath ? Theme.screenshotPath.split("/").pop() : ""))
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 84; height: 32; radius: 16
                        color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: Theme.borderSubtle
                        Text { anchors.centerIn: parent; text: "Cerrar"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Theme.screenshotEditorOpen = false }
                    }

                    Rectangle {
                        width: 110; height: 32; radius: 16
                        color: Theme.accentSoft; border.width: 1; border.color: Theme.accent
                        Text { anchors.centerIn: parent; text: "󰆏 Copiar"; color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shotWin.saveAndCopy(false) }
                    }

                    Rectangle {
                        width: 142; height: 32; radius: 16
                        color: Theme.accent
                        Text { anchors.centerIn: parent; text: "✓ Guardar y cerrar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shotWin.saveAndCopy(true) }
                    }
                }
            }
        }
    }
}

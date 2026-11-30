import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

PanelWindow {
    id: osdWin

    visible: osdPill.opacity > 0.01 || showing

    anchors {
        bottom: true
    }
    margins {
        bottom: 84
    }

    implicitWidth: 320
    implicitHeight: 68
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "aphelio-osd"
    mask: Region {}

    property bool showing: false
    property string osdIcon: "󰕾"
    property string osdLabel: "Volumen"
    property int osdValue: 75
    readonly property bool isBrightness: osdLabel.toLowerCase().indexOf("brillo") !== -1
    readonly property bool isMuted: osdLabel.toLowerCase().indexOf("silencio") !== -1 || (!isBrightness && osdValue === 0)
    readonly property color barPrimary: isBrightness ? "#fbbf24" : (isMuted ? "#f43f5e" : "#34d399")
    readonly property color barSecondary: isBrightness ? "#f59e0b" : (isMuted ? "#e11d48" : Theme.accent)

    Timer {
        id: hideTimer
        interval: Theme.osdDurationMs > 0 ? Theme.osdDurationMs : 1800
        repeat: false
        onTriggered: osdWin.showing = false
    }

    Connections {
        target: Theme
        function onOsdRequested(icon, label, value) {
            if (Theme.ccOpen || Theme.locked) return;
            osdWin.osdIcon = icon || "󰕾";
            osdWin.osdLabel = label || "Ajuste";
            osdWin.osdValue = Math.max(0, Math.min(100, value));
            osdWin.showing = true;
            osdIconCanvas.requestPaint();
            hideTimer.restart();
        }
    }

    onOsdValueChanged: osdIconCanvas.requestPaint()

    Rectangle {
        id: osdPill
        anchors.fill: parent
        radius: 22
        border.width: 1
        border.color: Qt.rgba(osdWin.barPrimary.r, osdWin.barPrimary.g, osdWin.barPrimary.b, 0.28)
        opacity: osdWin.showing ? 1.0 : 0.0
        scale: osdWin.showing ? 1.0 : 0.94

        transform: Translate {
            y: osdWin.showing ? 0 : 14
            Behavior on y {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
        }

        gradient: Gradient {
            GradientStop { position: 0.0; color: "#14161e" }
            GradientStop { position: 1.0; color: "#0a0b10" }
        }

        Behavior on opacity {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        // Specular highlight top line
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            height: 1
            color: Qt.rgba(1, 1, 1, 0.14)
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 14

            // Vector Icon Badge (Sun for Brightness, Dynamic Speaker Waves for Volume)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                height: 40
                radius: 14
                color: Qt.rgba(osdWin.barPrimary.r, osdWin.barPrimary.g, osdWin.barPrimary.b, 0.14)
                border.width: 1
                border.color: Qt.rgba(osdWin.barPrimary.r, osdWin.barPrimary.g, osdWin.barPrimary.b, 0.28)

                Canvas {
                    id: osdIconCanvas
                    anchors.centerIn: parent
                    width: 22
                    height: 22
                    antialiasing: true
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = osdWin.barPrimary;
                        ctx.lineWidth = 1.85;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";

                        if (osdWin.isBrightness) {
                            const cx = 11, cy = 11;
                            ctx.beginPath();
                            ctx.arc(cx, cy, 4.2, 0, Math.PI * 2);
                            ctx.stroke();
                            const rot = (osdWin.osdValue / 100.0) * Math.PI * 0.5;
                            for (let i = 0; i < 8; i++) {
                                const a = rot + (i * Math.PI / 4);
                                ctx.beginPath();
                                ctx.moveTo(cx + Math.cos(a) * 6.8, cy + Math.sin(a) * 6.8);
                                ctx.lineTo(cx + Math.cos(a) * 9.2, cy + Math.sin(a) * 9.2);
                                ctx.stroke();
                            }
                        } else {
                            // Speaker body
                            ctx.beginPath();
                            ctx.moveTo(3, 9);
                            ctx.lineTo(6.5, 9);
                            ctx.lineTo(11, 5);
                            ctx.lineTo(11, 17);
                            ctx.lineTo(6.5, 13);
                            ctx.lineTo(3, 13);
                            ctx.closePath();
                            ctx.stroke();

                            if (osdWin.isMuted) {
                                ctx.beginPath();
                                ctx.moveTo(14.5, 8.5);
                                ctx.lineTo(19, 13.5);
                                ctx.moveTo(19, 8.5);
                                ctx.lineTo(14.5, 13.5);
                                ctx.stroke();
                            } else {
                                if (osdWin.osdValue > 0) {
                                    ctx.beginPath();
                                    ctx.arc(12.2, 11, 3.6, -Math.PI * 0.35, Math.PI * 0.35);
                                    ctx.stroke();
                                }
                                if (osdWin.osdValue >= 50) {
                                    ctx.beginPath();
                                    ctx.arc(12.2, 11, 6.6, -Math.PI * 0.38, Math.PI * 0.38);
                                    ctx.stroke();
                                }
                            }
                        }
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 54
                spacing: 8

                Row {
                    width: parent.width
                    Text {
                        text: osdWin.osdLabel
                        color: "#f4f4f5"
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        width: parent.width - 42
                        elide: Text.ElideRight
                    }
                    Text {
                        text: osdWin.osdValue + "%"
                        color: osdWin.barPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.bold: true
                        horizontalAlignment: Text.AlignRight
                        width: 42
                    }
                }

                // Chunky Pill Bar with glow
                ClippingRectangle {
                    width: parent.width
                    height: 12
                    radius: 6
                    color: Qt.rgba(1, 1, 1, 0.08)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(osdWin.osdValue > 0 ? 12 : 0, parent.width * (osdWin.osdValue / 100.0))
                        radius: 6
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: osdWin.barPrimary }
                            GradientStop { position: 1.0; color: osdWin.barSecondary }
                        }
                        Behavior on width {
                            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }
    }
}

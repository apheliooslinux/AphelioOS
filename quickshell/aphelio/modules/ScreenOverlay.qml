import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: overlayWin

    visible: warmLayer.opacity > 0.005
        || dimLayer.opacity > 0.005
        || Theme.recordingActive
        || Theme.nightLightActive
        || Theme.screenCornersEnabled
        || (!Theme.hasBacklight && Theme.brightnessPct < 100)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "aphelio-screen-overlay"

    // Click-through en toda la pantalla para no bloquear interacción
    mask: Region {}

    Rectangle {
        id: warmLayer
        anchors.fill: parent
        color: "#ff8c24"
        opacity: Theme.nightLightActive ? 0.16 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
        }
    }

    Rectangle {
        id: dimLayer
        anchors.fill: parent
        color: "#000000"
        opacity: (!Theme.hasBacklight && Theme.brightnessPct < 100)
            ? Math.max(0.0, Math.min(0.72, (100 - Theme.brightnessPct) / 100.0 * 0.72))
            : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }
    }

    // Esquinas redondeadas de pantalla (estilo Noctalia)
    Canvas {
        id: cornersCanvas
        visible: Theme.screenCornersEnabled
        anchors.fill: parent
        property int cr: Theme.screenCornerRadius
        onCrChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const r = Math.max(4, cr);
            ctx.fillStyle = "#000000";
            // Top-left
            ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(r, 0); ctx.arc(r, r, r, -Math.PI / 2, Math.PI, true); ctx.closePath(); ctx.fill();
            // Top-right
            ctx.beginPath(); ctx.moveTo(width, 0); ctx.lineTo(width, r); ctx.arc(width - r, r, r, 0, -Math.PI / 2, true); ctx.closePath(); ctx.fill();
            // Bottom-left
            ctx.beginPath(); ctx.moveTo(0, height); ctx.lineTo(0, height - r); ctx.arc(r, height - r, r, Math.PI, Math.PI / 2, true); ctx.closePath(); ctx.fill();
            // Bottom-right
            ctx.beginPath(); ctx.moveTo(width, height); ctx.lineTo(width - r, height); ctx.arc(width - r, height - r, r, Math.PI / 2, 0, true); ctx.closePath(); ctx.fill();
        }
    }

    Rectangle {
        visible: Theme.recordingActive && !Theme.ccOpen
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 56
        anchors.rightMargin: 16
        width: recRow.implicitWidth + 20
        height: 28
        radius: 14
        color: Qt.rgba(10 / 255, 14 / 255, 24 / 255, 0.88)
        border.width: 1
        border.color: "#f43f5e"

        Row {
            id: recRow
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                id: recDot
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: "#f43f5e"

                SequentialAnimation on opacity {
                    running: Theme.recordingActive && !Theme.ccOpen
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.25; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.25; to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "REC"
                color: "#fda4af"
                font.family: Theme.fontMono
                font.pixelSize: 11
                font.bold: true
            }
        }
    }
}

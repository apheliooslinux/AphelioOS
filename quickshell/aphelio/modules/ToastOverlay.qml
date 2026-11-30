import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: toastWin

    visible: toastCard.opacity > 0.01 || showing

    anchors {
        top: true
        right: true
    }
    margins {
        top: 54
        right: 16
    }

    implicitWidth: 320
    implicitHeight: Math.max(66, toastCol.implicitHeight + 24)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "aphelio-toast"

    property bool showing: false
    property string appName: ""
    property string summary: ""
    property string body: ""

    function show(app, sum, bdy) {
        if (Theme.dndActive || Theme.ccOpen || Theme.locked) return;
        appName = app || "Aphelio OS";
        summary = sum || "Notificación";
        body = bdy || "";
        showing = true;
        hideTimer.restart();
    }

    Timer {
        id: hideTimer
        interval: 3200
        repeat: false
        onTriggered: toastWin.showing = false
    }

    Rectangle {
        id: toastCard
        anchors.fill: parent
        radius: 20
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.accent
        opacity: toastWin.showing ? 1.0 : 0.0
        transform: Translate {
            x: toastWin.showing ? 0 : 28
            Behavior on x {
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        Column {
            id: toastCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 12
            spacing: 2

            Text {
                width: parent.width
                text: toastWin.appName
                color: Theme.accent
                font.family: Theme.fontSans
                font.pixelSize: 10
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: toastWin.summary
                color: Theme.textPrimary
                font.family: Theme.fontSans
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                visible: toastWin.body.length > 0
                width: parent.width
                text: toastWin.body
                color: Theme.textSecondary
                font.family: Theme.fontSans
                font.pixelSize: 10
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                hideTimer.stop();
                toastWin.showing = false;
            }
        }
    }
}

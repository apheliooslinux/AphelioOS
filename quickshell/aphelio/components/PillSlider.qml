import QtQuick
import Quickshell.Widgets
import ".."

ClippingRectangle {
    id: root

    property real value: 75
    property real minValue: 0
    property real maxValue: 100
    property string iconGlyph: "󰕾"
    readonly property bool dragging: sliderMouse.pressed

    signal moved(int newValue)

    implicitHeight: 34
    height: 34
    radius: 17
    color: Qt.rgba(1, 1, 1, 0.08)
    border.width: 1
    border.color: (sliderHover.hovered || root.dragging) ? Theme.accent : Theme.borderSubtle

    Behavior on border.color {
        ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    readonly property real normRatio: Math.max(0.0, Math.min(1.0, (value - minValue) / Math.max(1.0, maxValue - minValue)))

    Rectangle {
        id: fillBar
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.max(height, root.width * root.normRatio)
        radius: 17

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.accentLight }
            GradientStop { position: 1.0; color: Theme.accent }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: 1
            color: Qt.rgba(1, 1, 1, 0.35)
        }

        Behavior on width {
            enabled: !root.dragging
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
    }

    Text {
        anchors.left: parent.left
        anchors.leftMargin: 13
        anchors.verticalCenter: parent.verticalCenter
        text: root.iconGlyph
        color: "#090d16"
        font.family: Theme.fontMono
        font.pixelSize: 15
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 13
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(root.value) + "%"
        color: Theme.textPrimary
        font.family: Theme.fontMono
        font.pixelSize: 11
        font.bold: true
    }

    HoverHandler { id: sliderHover }

    MouseArea {
        id: sliderMouse
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        function updateFromX(mx) {
            const ratio = Math.max(0.0, Math.min(1.0, mx / Math.max(1, width)));
            const nv = Math.round(root.minValue + ratio * (root.maxValue - root.minValue));
            if (nv !== Math.round(root.value)) {
                root.value = nv;
                root.moved(nv);
            }
        }

        onPressed: function(mouse) { updateFromX(mouse.x); }
        onPositionChanged: function(mouse) { if (pressed) updateFromX(mouse.x); }
    }
}

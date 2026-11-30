import QtQuick
import ".."

Rectangle {
    id: pill

    property bool clickable: false
    property bool activeGlow: false
    property bool showBubble: true
    readonly property bool hovered: hoverHandler.hovered

    signal clicked()

    radius: Theme.radiusPill
    border.width: showBubble ? 1 : (activeGlow ? 1 : 0)
    border.color: showBubble
        ? ((activeGlow || (hovered && clickable)) ? Theme.accent : Theme.borderSubtle)
        : (activeGlow ? Theme.accent : "transparent")
    scale: (mouseArea.pressed && clickable) ? 0.96 : ((hovered && clickable) ? 1.02 : 1.0)

    gradient: Gradient {
        GradientStop {
            position: 0.0
            color: !pill.showBubble
                ? ((pill.hovered && pill.clickable) ? Qt.rgba(1, 1, 1, 0.09) : (pill.activeGlow ? Theme.accentSoft : "transparent"))
                : ((pill.hovered && pill.clickable)
                    ? Qt.rgba(22 / 255, 32 / 255, 54 / 255, Math.min(0.98, Theme.glassOpacity + 0.16))
                    : Theme.glassTop)
            Behavior on color {
                ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
        }
        GradientStop {
            position: 1.0
            color: !pill.showBubble
                ? ((pill.hovered && pill.clickable) ? Qt.rgba(1, 1, 1, 0.06) : (pill.activeGlow ? Theme.accentSoft : "transparent"))
                : ((pill.hovered && pill.clickable)
                    ? Qt.rgba(12 / 255, 18 / 255, 32 / 255, Math.min(0.98, Theme.glassOpacity + 0.12))
                    : Theme.glassBottom)
            Behavior on color {
                ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
            }
        }
    }

    Behavior on border.color {
        ColorAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    Behavior on implicitWidth {
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }
    Behavior on scale {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    Rectangle {
        visible: pill.showBubble
        anchors.top: parent.top
        anchors.topMargin: 1
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: pill.radius * 0.7
        anchors.rightMargin: pill.radius * 0.7
        height: 1
        color: Theme.specularLine
    }

    HoverHandler {
        id: hoverHandler
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: pill.clickable
        cursorShape: pill.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: pill.clicked()
    }
}

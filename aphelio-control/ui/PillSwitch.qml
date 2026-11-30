import QtQuick

Rectangle {
    id: root
    property bool checked: false
    property color accentColor: "#38bdf8"
    signal toggled(bool value)

    width: 42
    height: 22
    radius: 11
    color: checked ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.28) : Qt.rgba(1, 1, 1, 0.08)
    border.width: 1
    border.color: checked ? accentColor : Qt.rgba(1, 1, 1, 0.14)

    Behavior on color { ColorAnimation { duration: 160 } }
    Behavior on border.color { ColorAnimation { duration: 160 } }

    Rectangle {
        width: 16
        height: 16
        radius: 8
        y: 2
        x: root.checked ? parent.width - width - 3 : 3
        color: root.checked ? root.accentColor : "#a1a1aa"
        Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 160 } }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}

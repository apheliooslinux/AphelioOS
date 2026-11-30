import QtQuick

Rectangle {
    id: root
    property bool interactive: false
    property bool hovered: false

    radius: 22
    color: hovered && interactive ? "#141926" : "#0e121c"
    border.width: 1
    border.color: hovered && interactive ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

    Behavior on color { ColorAnimation { duration: 180 } }
    Behavior on border.color { ColorAnimation { duration: 180 } }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: 21
        color: "transparent"
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.038) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.008) }
        }
    }
}

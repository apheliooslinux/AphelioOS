import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import ".."

ClippingRectangle {
    id: root

    property real panelX: 0
    property real panelY: 0
    property real screenW: 1920
    property real screenH: 1080
    property int cornerRadius: Theme.radiusPanel
    property color tintTop: Theme.panelTop
    property color tintBottom: Theme.panelBottom
    property real blurAmount: 0.75
    property int blurRadius: 14

    radius: cornerRadius
    color: "transparent"

    Item {
        x: -root.panelX
        y: -root.panelY
        width: 320
        height: 180
        transformOrigin: Item.TopLeft
        scale: Math.max(root.screenW / 320.0, root.screenH / 180.0)
        visible: root.visible && !Theme.isVideoFile(Theme.currentWallpaper) && wallSrc.status === Image.Ready

        Image {
            id: wallSrc
            anchors.fill: parent
            sourceSize: Qt.size(320, 180)
            cache: false
            smooth: true
            visible: false
            source: (root.visible && !Theme.isVideoFile(Theme.currentWallpaper)) ? ("file://" + Theme.currentWallpaper) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        MultiEffect {
            anchors.fill: wallSrc
            source: wallSrc
            blurEnabled: true
            blur: root.blurAmount
            blurMax: 8
            autoPaddingEnabled: false
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.tintTop }
            GradientStop { position: 1.0; color: root.tintBottom }
        }
    }

    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: 1
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Math.max(14, root.cornerRadius * 0.8)
        anchors.rightMargin: Math.max(14, root.cornerRadius * 0.8)
        height: 1
        color: Theme.specularLine
    }
}

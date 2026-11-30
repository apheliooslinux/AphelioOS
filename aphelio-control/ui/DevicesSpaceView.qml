import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root
    property color accentColor: "#38bdf8"

    ColumnLayout {
        anchors.fill: parent
        spacing: 14

        // Top Control Bar
        GlassCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 68
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 12

                ColumnLayout {
                    spacing: 2
                    Text { text: "ESPACIO DE DISPOSITIVOS & DRIVERS"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                    Text {
                        text: backend.devices.length + " periféricos detectados · " + (backend.missingDriversCount > 0 ? backend.missingDriversCount + " requieren driver" : "Todos los drivers activos")
                        color: "#f7f2e6"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                }

                Item { Layout.fillWidth: true }

                // Install All Missing Drivers Button
                Rectangle {
                    visible: backend.missingDriversCount > 0
                    height: 34
                    width: lblAll.implicitWidth + 28
                    radius: 999
                    color: Qt.rgba(251, 113, 133, 0.18)
                    border.width: 1
                    border.color: "#fb7185"
                    Text { id: lblAll; anchors.centerIn: parent; text: "Instalar Todos (" + backend.missingDriversCount + ")"; color: "#fb7185"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.installAllMissingDrivers()
                    }
                }

                // Radar Scan Button
                Rectangle {
                    height: 34
                    width: lblScan.implicitWidth + 36
                    radius: 999
                    color: backend.scanning ? Qt.rgba(56, 189, 248, 0.22) : "#f7f2e6"
                    border.width: 1
                    border.color: backend.scanning ? "#38bdf8" : "#f7f2e6"
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Rectangle {
                            width: 8; height: 8; radius: 4
                            anchors.verticalCenter: parent.verticalCenter
                            color: backend.scanning ? "#38bdf8" : "#090a0d"
                            SequentialAnimation on opacity {
                                running: backend.scanning
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.2; duration: 400 }
                                NumberAnimation { to: 1.0; duration: 400 }
                            }
                        }
                        Text {
                            id: lblScan
                            text: backend.scanning ? "Escaneando buses..." : "Detectar Dispositivos"
                            color: backend.scanning ? "#38bdf8" : "#090a0d"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.scanDevices()
                    }
                }
            }
        }

        // Driver Install Progress + Live Console (when active or has log)
        GlassCard {
            visible: backend.installingDriver || backend.installLog.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: 112
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: backend.installingDriver ? "Instalando driver vía pacman / DKMS..." : "Consola udev / pacman"; color: "#38bdf8"; font.pixelSize: 11; font.weight: Font.DemiBold }
                    Item { Layout.fillWidth: true }
                    Text { text: backend.installProgress + "%"; color: "#f7f2e6"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                }
                Rectangle {
                    Layout.fillWidth: true; height: 5; radius: 3; color: Qt.rgba(1,1,1,0.08)
                    Rectangle { height: 5; radius: 3; color: "#34d399"; width: parent.width * (backend.installProgress / 100.0) }
                }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    TextArea {
                        readOnly: true
                        text: backend.installLog
                        color: "#a1a1aa"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 10
                        background: Rectangle { color: "transparent" }
                    }
                }
            }
        }

        // Devices Grid Stage
        ScrollView {
            id: devScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            GridLayout {
                width: devScroll.availableWidth
                columns: devScroll.availableWidth > 860 ? 3 : 2
                columnSpacing: 14
                rowSpacing: 14

                Repeater {
                    model: backend.devices

                    GlassCard {
                        Layout.fillWidth: true
                        Layout.preferredWidth: (devScroll.availableWidth - (devScroll.availableWidth > 860 ? 28 : 14)) / (devScroll.availableWidth > 860 ? 3 : 2)
                        Layout.preferredHeight: 196
                        interactive: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                // Category Badge
                                Rectangle {
                                    height: 22
                                    width: catLbl.implicitWidth + 16
                                    radius: 999
                                    color: Qt.rgba(1, 1, 1, 0.06)
                                    Text { id: catLbl; anchors.centerIn: parent; text: (modelData.category || "device").toUpperCase(); color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                }
                                Item { Layout.fillWidth: true }
                                // Driver Status Pill
                                Rectangle {
                                    height: 22
                                    width: drvBadge.implicitWidth + 16
                                    radius: 999
                                    color: modelData.driver_installed ? Qt.rgba(52, 211, 153, 0.14) : Qt.rgba(251, 191, 36, 0.16)
                                    border.width: 1
                                    border.color: modelData.driver_installed ? Qt.rgba(52, 211, 153, 0.35) : Qt.rgba(251, 191, 36, 0.4)
                                    Text {
                                        id: drvBadge
                                        anchors.centerIn: parent
                                        text: modelData.driver_installed ? "Driver activo" : "Requiere driver"
                                        color: modelData.driver_installed ? "#34d399" : "#fbbf24"
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                    }
                                }
                            }

                            Text {
                                text: modelData.name || "Periférico"
                                color: "#f7f2e6"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.bus || "Bus Linux"
                                color: "#71717a"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: modelData.driver_label + (modelData.battery >= 0 ? (" · Bat " + modelData.battery + "%") : "")
                                color: "#a1a1aa"
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Item { Layout.fillHeight: true }

                            // Aura LED Live Strip + Action
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 4
                                    radius: 2
                                    color: modelData.aura_supported ? root.accentColor : Qt.rgba(1, 1, 1, 0.1)
                                }
                                Rectangle {
                                    visible: !modelData.driver_installed
                                    height: 26
                                    width: instLbl.implicitWidth + 18
                                    radius: 999
                                    color: "#f7f2e6"
                                    Text { id: instLbl; anchors.centerIn: parent; text: "Instalar " + modelData.driver_pkg; color: "#090a0d"; font.pixelSize: 10; font.weight: Font.DemiBold }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: backend.installDriver(modelData.driver_pkg)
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

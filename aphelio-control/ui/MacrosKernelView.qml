import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root
    property int dpiVal: 1600
    property int pollingVal: 1000

    RowLayout {
        anchors.fill: parent
        spacing: 14

        // LEFT: Macros Wayland (M1-M4) + Ratón DPI/Polling
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            GlassCard {
                Layout.fillWidth: true
                Layout.preferredHeight: 220
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 10
                    Text { text: "MACROS WAYLAND (YDOTOOL / LABWC)"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                    GridLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        columns: 2; columnSpacing: 10; rowSpacing: 10
                        Repeater {
                            model: [
                                { slot: "M1", desc: "Lanzar GameMode Turbo" },
                                { slot: "M2", desc: "Captura HDR + Clip" },
                                { slot: "M3", desc: "Silenciar Micrófono PipeWire" },
                                { slot: "M4", desc: "Alternar Perfil Nocturno" }
                            ]
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true
                                radius: 14; color: Qt.rgba(1,1,1,0.04); border.width: 1; border.color: Qt.rgba(1,1,1,0.09)
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                                    Rectangle {
                                        width: 30; height: 30; radius: 8; color: Qt.rgba(56, 189, 248, 0.16); border.width: 1; border.color: "#38bdf8"
                                        Text { anchors.centerIn: parent; text: modelData.slot; color: "#38bdf8"; font.family: "JetBrains Mono"; font.pixelSize: 11; font.bold: true }
                                    }
                                    Text { text: modelData.desc; color: "#e4e4e7"; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.triggerMacro(modelData.slot, modelData.desc) }
                            }
                        }
                    }
                }
            }

            // Mouse DPI & Polling
            GlassCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 12
                    Text { text: "RATÓN GAMING · LIBRATBAG"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Etapa DPI"; color: "#d4d4d8"; font.pixelSize: 12; Layout.fillWidth: true }
                        Text { text: root.dpiVal + " DPI"; color: "#38bdf8"; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                    }
                    Slider { Layout.fillWidth: true; from: 400; to: 12800; stepSize: 200; value: root.dpiVal; onMoved: root.dpiVal = Math.round(value) }

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Polling Rate"; color: "#d4d4d8"; font.pixelSize: 12; Layout.fillWidth: true }
                        Row {
                            spacing: 6
                            Repeater {
                                model: [250, 500, 1000, 2000]
                                Rectangle {
                                    height: 26; width: 54; radius: 999
                                    color: root.pollingVal === modelData ? "#f7f2e6" : Qt.rgba(1,1,1,0.05)
                                    Text { anchors.centerIn: parent; text: modelData + "Hz"; font.family: "JetBrains Mono"; font.pixelSize: 10; color: root.pollingVal === modelData ? "#090a0d" : "#a1a1aa" }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pollingVal = modelData }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                    Rectangle {
                        Layout.fillWidth: true; height: 34; radius: 999; color: "#f7f2e6"
                        Text { anchors.centerIn: parent; text: "Aplicar vía ratbagctl"; color: "#090a0d"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.applyMouseConfig(root.dpiVal, root.pollingVal) }
                    }
                }
            }
        }

        // RIGHT: Kernel & Ananicy-cpp Monitor
        GlassCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: 2
                        Text { text: "KERNEL APHELIO & ANANICY-CPP"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                        Text { text: backend.telemetry.kernel || "linux-aphelio"; color: "#f7f2e6"; font.family: "JetBrains Mono"; font.pixelSize: 13; font.bold: true }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 30; width: 145; radius: 999; color: Qt.rgba(56,189,248,0.16); border.width: 1; border.color: "#38bdf8"
                        Text { anchors.centerIn: parent; text: "aphelio-hw-detect"; color: "#38bdf8"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.launchTool("aphelio-hw-detect") }
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ListView {
                        model: backend.ananicyRules
                        spacing: 8
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 54
                            radius: 14
                            color: Qt.rgba(1,1,1,0.03)
                            border.width: 1
                            border.color: Qt.rgba(1,1,1,0.07)
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 2
                                    Text { text: modelData.name; color: "#f7f2e6"; font.family: "JetBrains Mono"; font.pixelSize: 12; font.bold: true }
                                    Text { text: modelData.desc; color: "#a1a1aa"; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                                }
                                Rectangle {
                                    height: 22; width: niceLbl.implicitWidth + 16; radius: 999
                                    color: Qt.rgba(52, 211, 153, 0.14); border.width: 1; border.color: Qt.rgba(52, 211, 153, 0.35)
                                    Text { id: niceLbl; anchors.centerIn: parent; text: "nice " + modelData.nice; color: "#34d399"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

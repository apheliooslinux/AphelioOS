import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root

    ColumnLayout {
        anchors.fill: parent
        spacing: 14

        GlassCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 68
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                ColumnLayout {
                    spacing: 2
                    Text { text: "BIBLIOTECA DE JUEGOS · APHELIO GAMEMODE"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                    Text { text: backend.games.length + " títulos detectados (Steam / Proton / Nativo)"; color: "#f7f2e6"; font.pixelSize: 14; font.weight: Font.DemiBold }
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    height: 32; width: 130; radius: 999; color: Qt.rgba(1,1,1,0.06); border.width: 1; border.color: Qt.rgba(1,1,1,0.12)
                    Text { anchors.centerIn: parent; text: "Re-escanear"; color: "#f7f2e6"; font.pixelSize: 12; font.weight: Font.Medium }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.scanGames() }
                }
            }
        }

        ScrollView {
            id: gameScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true

            GridLayout {
                width: gameScroll.availableWidth
                columns: 2
                columnSpacing: 14
                rowSpacing: 14

                Repeater {
                    model: backend.games

                    GlassCard {
                        id: gCard
                        Layout.fillWidth: true
                        Layout.preferredWidth: (gameScroll.availableWidth - 14) / 2
                        Layout.preferredHeight: 164
                        interactive: true

                        property bool useNtsync: modelData.ntsync !== false
                        property bool useFsr: modelData.fsr !== false
                        property bool useMangohud: modelData.mangohud === true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    spacing: 2
                                    Text { text: modelData.name; color: "#f7f2e6"; font.pixelSize: 15; font.weight: Font.DemiBold }
                                    Text { text: modelData.platform + " · Perfil " + modelData.profile; color: "#a1a1aa"; font.pixelSize: 11 }
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    height: 32; width: 92; radius: 999; color: "#f7f2e6"
                                    Text { anchors.centerIn: parent; text: "Jugar"; color: "#090a0d"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: backend.launchGame(modelData.name, modelData.launch, gCard.useNtsync, gCard.useFsr, gCard.useMangohud)
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Runtime Env Pills
                            Row {
                                spacing: 8
                                Rectangle {
                                    height: 24; width: ntLbl.implicitWidth + 18; radius: 999
                                    color: gCard.useNtsync ? Qt.rgba(52, 211, 153, 0.16) : Qt.rgba(1,1,1,0.04)
                                    border.width: 1; border.color: gCard.useNtsync ? "#34d399" : Qt.rgba(1,1,1,0.1)
                                    Text { id: ntLbl; anchors.centerIn: parent; text: "PROTON_NTSYNC"; color: gCard.useNtsync ? "#34d399" : "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: gCard.useNtsync = !gCard.useNtsync }
                                }
                                Rectangle {
                                    height: 24; width: fsrLbl.implicitWidth + 18; radius: 999
                                    color: gCard.useFsr ? Qt.rgba(56, 189, 248, 0.16) : Qt.rgba(1,1,1,0.04)
                                    border.width: 1; border.color: gCard.useFsr ? "#38bdf8" : Qt.rgba(1,1,1,0.1)
                                    Text { id: fsrLbl; anchors.centerIn: parent; text: "FSR"; color: gCard.useFsr ? "#38bdf8" : "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: gCard.useFsr = !gCard.useFsr }
                                }
                                Rectangle {
                                    height: 24; width: mhLbl.implicitWidth + 18; radius: 999
                                    color: gCard.useMangohud ? Qt.rgba(251, 113, 133, 0.16) : Qt.rgba(1,1,1,0.04)
                                    border.width: 1; border.color: gCard.useMangohud ? "#fb7185" : Qt.rgba(1,1,1,0.1)
                                    Text { id: mhLbl; anchors.centerIn: parent; text: "MANGOHUD"; color: gCard.useMangohud ? "#fb7185" : "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: gCard.useMangohud = !gCard.useMangohud }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

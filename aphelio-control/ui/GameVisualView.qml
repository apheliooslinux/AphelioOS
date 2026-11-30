import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root
    property string activeVisual: "Default"
    property int kelvin: 6500

    ColumnLayout {
        anchors.fill: parent
        spacing: 14

        GlassCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 74
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                ColumnLayout {
                    spacing: 2
                    Text { text: "GAMEVISUAL HDR · WAYLAND"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                    Text { text: "Calibración cromática y temperatura vía wlsunset / wl-gammarelay-rs"; color: "#f7f2e6"; font.pixelSize: 14; font.weight: Font.DemiBold }
                }
                Item { Layout.fillWidth: true }
                Text { text: root.kelvin + " K"; color: "#38bdf8"; font.family: "JetBrains Mono"; font.pixelSize: 16; font.bold: true }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 4
            columnSpacing: 12
            rowSpacing: 12

            Repeater {
                model: [
                    { name: "Default", desc: "sRGB equilibrado nativo", k: 6500 },
                    { name: "Racing", desc: "Baja latencia y contraste limpio", k: 6800 },
                    { name: "Scenery", desc: "Saturación HDR orgánica", k: 6600 },
                    { name: "RTS/RPG", desc: "Claridad en sombras y minimapa", k: 6700 },
                    { name: "FPS", desc: "Realce de siluetas en zonas oscuras", k: 7200 },
                    { name: "Cinema", desc: "Curva DCI-P3 cálida", k: 6000 },
                    { name: "Eyecare", desc: "Filtro de luz azul nocturno", k: 4800 }
                ]

                GlassCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    interactive: true
                    border.color: root.activeVisual === modelData.name ? "#38bdf8" : Qt.rgba(1,1,1,0.08)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 6
                        Text { text: modelData.name; color: root.activeVisual === modelData.name ? "#38bdf8" : "#f7f2e6"; font.pixelSize: 15; font.weight: Font.DemiBold }
                        Text { text: modelData.desc; color: "#a1a1aa"; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                        Item { Layout.fillHeight: true }
                        Text { text: modelData.k + " K"; color: "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.activeVisual = modelData.name;
                            root.kelvin = modelData.k;
                            backend.applyGameVisual(modelData.name, modelData.k);
                        }
                    }
                }
            }
        }

        GlassCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 74
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                spacing: 16
                Text { text: "Temperatura Manual (4500K – 8000K)"; color: "#d4d4d8"; font.pixelSize: 13 }
                Slider {
                    Layout.fillWidth: true
                    from: 4500; to: 8000; stepSize: 100
                    value: root.kelvin
                    onMoved: root.kelvin = Math.round(value)
                }
                Rectangle {
                    height: 34; width: 120; radius: 999; color: "#f7f2e6"
                    Text { anchors.centerIn: parent; text: "Aplicar " + root.kelvin + "K"; color: "#090a0d"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.applyGameVisual(root.activeVisual, root.kelvin) }
                }
            }
        }
    }
}

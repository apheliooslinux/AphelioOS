import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root
    property string selectedColor: "#38bdf8"
    property string selectedEffect: "Onda"
    property int speedVal: 65
    property int brightnessVal: 85
    property real phase: 0.0

    signal accentPicked(string hex)

    Timer {
        interval: 16
        running: root.visible
        repeat: true
        onTriggered: {
            root.phase += 0.02 + (root.speedVal / 100.0) * 0.07;
            auraStage.requestPaint();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 14

        // Top Stage Preview (60fps Canvas)
        GlassCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 230

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: 2
                        Text { text: "AURA SYNC STUDIO"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                        Text { text: "Sincronización OpenRGB + sysfs/leds (" + backend.devices.length + " equipos)"; color: "#f7f2e6"; font.pixelSize: 14; font.weight: Font.DemiBold }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        height: 32; width: syncLbl.implicitWidth + 26; radius: 999
                        color: Qt.rgba(1,1,1,0.06); border.width: 1; border.color: Qt.rgba(1,1,1,0.14)
                        Text { id: syncLbl; anchors.centerIn: parent; text: "Sincronizar Shell"; color: "#f7f2e6"; font.pixelSize: 12; font.weight: Font.Medium }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: backend.syncShellColor(root.selectedColor)
                        }
                    }
                }

                Canvas {
                    id: auraStage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    antialiasing: true
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        var w = width, h = height;
                        var bars = 28;
                        var gap = w / bars;
                        for (var i = 0; i < bars; i++) {
                            var amp = 0.5 + 0.45 * Math.sin(root.phase + i * 0.35);
                            if (root.selectedEffect === "Estático") amp = 0.72;
                            else if (root.selectedEffect === "Pulso") amp = 0.35 + 0.55 * (0.5 + 0.5 * Math.sin(root.phase));
                            else if (root.selectedEffect === "Destello") amp = (Math.sin(root.phase * 2.5 + i) > 0.4) ? 0.95 : 0.15;

                            var bh = Math.max(12, amp * (h - 24) * (root.brightnessVal / 100.0));
                            var bx = i * gap + gap * 0.2;
                            var bw = Math.max(6, gap * 0.6);
                            var by = (h - bh) / 2;

                            if (root.selectedEffect === "Arcoíris") {
                                ctx.fillStyle = "hsl(" + Math.round((i * 14 + root.phase * 45) % 360) + ", 85%, 62%)";
                            } else {
                                ctx.fillStyle = root.selectedColor;
                            }
                            ctx.globalAlpha = 0.25 + 0.75 * (root.brightnessVal / 100.0);
                            ctx.beginPath();
                            ctx.roundedRect(bx, by, bw, bh, bw / 2, bw / 2);
                            ctx.fill();
                        }
                        ctx.globalAlpha = 1.0;
                    }
                }
            }
        }

        // Bottom Controls Row
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            // Effects & Palette
            GlassCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 12

                    Text { text: "EFECTO & PALETA"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: ["Estático", "Pulso", "Onda", "Arcoíris", "Destello", "Música PipeWire"]
                            Rectangle {
                                height: 32; width: efLbl.implicitWidth + 24; radius: 999
                                color: root.selectedEffect === modelData ? "#f7f2e6" : Qt.rgba(1,1,1,0.05)
                                border.width: 1; border.color: root.selectedEffect === modelData ? "#f7f2e6" : Qt.rgba(1,1,1,0.08)
                                Text { id: efLbl; anchors.centerIn: parent; text: modelData; font.pixelSize: 12; font.weight: Font.Medium; color: root.selectedEffect === modelData ? "#090a0d" : "#d4d4d8" }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectedEffect = modelData;
                                        backend.applyAura(root.selectedColor, root.selectedEffect, root.speedVal, root.brightnessVal);
                                    }
                                }
                            }
                        }
                    }

                    Text { text: "COLOR PRINCIPAL"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true; Layout.topMargin: 6 }
                    Row {
                        spacing: 10
                        Repeater {
                            model: ["#38bdf8", "#fb7185", "#34d399", "#f7f2e6", "#a78bfa", "#fbbf24", "#22d3ee"]
                            Rectangle {
                                width: 30; height: 30; radius: 15
                                color: modelData
                                border.width: root.selectedColor === modelData ? 3 : 1
                                border.color: root.selectedColor === modelData ? "#ffffff" : Qt.rgba(1,1,1,0.2)
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectedColor = modelData;
                                        root.accentPicked(modelData);
                                        backend.applyAura(root.selectedColor, root.selectedEffect, root.speedVal, root.brightnessVal);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Speed & Brightness
            GlassCard {
                Layout.preferredWidth: 320
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 14

                    Text { text: "DINÁMICA LED"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Velocidad"; color: "#d4d4d8"; font.pixelSize: 12; Layout.fillWidth: true }
                            Text { text: root.speedVal + "%"; color: root.selectedColor; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                        }
                        Slider { Layout.fillWidth: true; from: 10; to: 100; value: root.speedVal; onMoved: root.speedVal = Math.round(value) }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Brillo"; color: "#d4d4d8"; font.pixelSize: 12; Layout.fillWidth: true }
                            Text { text: root.brightnessVal + "%"; color: "#f7f2e6"; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                        }
                        Slider { Layout.fillWidth: true; from: 0; to: 100; value: root.brightnessVal; onMoved: root.brightnessVal = Math.round(value) }
                    }

                    Item { Layout.fillHeight: true }
                    Rectangle {
                        Layout.fillWidth: true; height: 38; radius: 999; color: "#f7f2e6"
                        Text { anchors.centerIn: parent; text: "Aplicar Aura Sync"; color: "#090a0d"; font.pixelSize: 12; font.weight: Font.DemiBold }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: backend.applyAura(root.selectedColor, root.selectedEffect, root.speedVal, root.brightnessVal)
                        }
                    }
                }
            }
        }
    }
}

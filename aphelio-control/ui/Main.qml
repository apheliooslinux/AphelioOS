import QtQuick
import QtQuick.Window

Window {
    id: win
    width: 1020
    height: 660
    minimumWidth: 860
    minimumHeight: 560
    visible: true
    title: "Aphelio Control — Centro de Rendimiento"
    color: "#06080c"

    readonly property color bgCard: "#0d1118"
    readonly property color bgCard2: "#121822"
    readonly property color borderCol: "#1e2634"
    readonly property color cyan: "#2dd4bf"
    readonly property color textMain: "#f4f4f5"
    readonly property color textMuted: "#94a3b8"

    Row {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 18

        // Sidebar izquierdo estilo Armoury Crate
        Rectangle {
            width: 240
            height: parent.height
            radius: 18
            color: bgCard
            border.color: borderCol
            border.width: 1

            Column {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 16

                Column {
                    spacing: 4
                    Text {
                        text: "APHELIO CONTROL"
                        color: cyan
                        font.pixelSize: 13
                        font.bold: true
                        font.letterSpacing: 1.5
                    }
                    Text {
                        text: "Hardware & Rendimiento"
                        color: textMuted
                        font.pixelSize: 12
                    }
                }

                Rectangle { width: parent.width; height: 1; color: borderCol }

                Column {
                    width: parent.width
                    spacing: 6

                    Text { text: "SISTEMA"; color: textMuted; font.pixelSize: 10; font.bold: true }
                    Text { text: "Kernel: " + backend.kernelVersion; color: textMain; font.pixelSize: 12; elide: Text.ElideRight; width: parent.width }
                    Text { text: "Scheduler: BORE · 1000 Hz"; color: cyan; font.pixelSize: 11 }
                    Text { text: "Red: BBRv3 + CAKE QoS"; color: textMuted; font.pixelSize: 11 }
                    Text { text: "Firewall UFW: " + (backend.ufwActive ? "Activo" : "Inactivo"); color: backend.ufwActive ? "#34d399" : "#f87171"; font.pixelSize: 11 }
                }

                Rectangle { width: parent.width; height: 1; color: borderCol }

                Column {
                    width: parent.width
                    spacing: 8

                    Text { text: "ACCESOS RÁPIDOS"; color: textMuted; font.pixelSize: 10; font.bold: true }

                    Repeater {
                        model: [
                            { label: "Monitor btop", cmd: "btop" },
                            { label: "Aphelio Doctor", cmd: "aphelio-doctor" },
                            { label: "Aphelio Store", cmd: "aphelio-store" },
                            { label: "Ajustes del Sistema", cmd: "settings" }
                        ]
                        delegate: Rectangle {
                            width: parent.width
                            height: 38
                            radius: 10
                            color: maQuick.containsMouse ? "#182130" : bgCard2
                            border.color: maQuick.containsMouse ? cyan : borderCol
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: textMain
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: maQuick
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: backend.launchTool(modelData.cmd)
                            }
                        }
                    }
                }
            }
        }

        // Contenido principal
        Column {
            width: parent.width - 258
            height: parent.height
            spacing: 16

            // Cabecera Hardware
            Rectangle {
                width: parent.width
                height: 88
                radius: 18
                color: bgCard
                border.color: borderCol
                border.width: 1

                Row {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 20

                    Column {
                        width: parent.width - 190
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Text { text: backend.cpuModel; color: textMain; font.pixelSize: 15; font.bold: true; elide: Text.ElideRight; width: parent.width }
                        Text { text: "GPU: " + backend.gpuModel; color: textMuted; font.pixelSize: 12; elide: Text.ElideRight; width: parent.width }
                    }

                    Rectangle {
                        width: 170
                        height: 44
                        radius: 22
                        anchors.verticalCenter: parent.verticalCenter
                        color: backend.gameModeActive ? cyan : bgCard2
                        border.color: cyan
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: backend.gameModeActive ? "GameMode: ON" : "GameMode: OFF"
                            color: backend.gameModeActive ? "#04100d" : cyan
                            font.pixelSize: 12
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: backend.toggleGameMode()
                        }
                    }
                }
            }

            // Tarjetas de telemetría en tiempo real
            Row {
                width: parent.width
                height: 170
                spacing: 14

                // CPU
                Rectangle {
                    width: (parent.width - 28) / 3
                    height: parent.height
                    radius: 16
                    color: bgCard
                    border.color: borderCol
                    border.width: 1

                    Column {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 10
                        Text { text: "PROCESADOR"; color: textMuted; font.pixelSize: 11; font.bold: true }
                        Text { text: backend.cpuPct + "%"; color: cyan; font.pixelSize: 34; font.bold: true }
                        Text { text: backend.cpuMhz + " MHz  •  " + (backend.cpuTemp > 0 ? backend.cpuTemp + "°C" : "Sensor OK"); color: textMain; font.pixelSize: 12 }
                        Rectangle {
                            width: parent.width; height: 6; radius: 3; color: "#1a2230"
                            Rectangle { width: Math.max(4, parent.width * backend.cpuPct / 100); height: 6; radius: 3; color: cyan }
                        }
                    }
                }

                // RAM & ZRAM
                Rectangle {
                    width: (parent.width - 28) / 3
                    height: parent.height
                    radius: 16
                    color: bgCard
                    border.color: borderCol
                    border.width: 1

                    Column {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 10
                        Text { text: "MEMORIA RAM"; color: textMuted; font.pixelSize: 11; font.bold: true }
                        Text { text: backend.ramPct + "%"; color: "#34d399"; font.pixelSize: 34; font.bold: true }
                        Text { text: backend.ramText + "  •  ZRAM: " + backend.zramUsed; color: textMain; font.pixelSize: 12 }
                        Rectangle {
                            width: parent.width; height: 6; radius: 3; color: "#1a2230"
                            Rectangle { width: Math.max(4, parent.width * backend.ramPct / 100); height: 6; radius: 3; color: "#34d399" }
                        }
                    }
                }

                // KERNEL & LATENCIA
                Rectangle {
                    width: (parent.width - 28) / 3
                    height: parent.height
                    radius: 16
                    color: bgCard
                    border.color: borderCol
                    border.width: 1

                    Column {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 8
                        Text { text: "MOTOR APHELIO"; color: textMuted; font.pixelSize: 11; font.bold: true }
                        Text { text: "BORE + ThinLTO"; color: textMain; font.pixelSize: 18; font.bold: true }
                        Text { text: "Preempción: Full 1000 Hz"; color: cyan; font.pixelSize: 12 }
                        Text { text: "ZRAM zstd + MGLRU + NTSYNC"; color: textMuted; font.pixelSize: 11 }
                    }
                }
            }

            // Selector de Perfil de Energía estilo Armoury Crate
            Rectangle {
                width: parent.width
                height: parent.height - 290
                radius: 18
                color: bgCard
                border.color: borderCol
                border.width: 1

                Column {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 16

                    Column {
                        spacing: 4
                        Text { text: "PERFIL DE RENDIMIENTO"; color: textMain; font.pixelSize: 15; font.bold: true }
                        Text { text: "Cambia el comportamiento del CPU, GPU y prioridades en tiempo real."; color: textMuted; font.pixelSize: 12 }
                    }

                    Row {
                        width: parent.width
                        height: 140
                        spacing: 14

                        Repeater {
                            model: [
                                { id: "power-saver", title: "Silencio", desc: "Mínimo ruido y batería máxima" },
                                { id: "balanced",    title: "Equilibrado", desc: "Fluidez diaria y bajo consumo" },
                                { id: "performance", title: "Turbo", desc: "Máxima potencia + GameMode" }
                            ]
                            delegate: Rectangle {
                                readonly property bool active: backend.powerProfile === modelData.id
                                width: (parent.width - 28) / 3
                                height: parent.height
                                radius: 14
                                color: active ? "#112826" : bgCard2
                                border.color: active ? cyan : borderCol
                                border.width: active ? 2 : 1

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 24
                                    spacing: 8
                                    Text {
                                        text: modelData.title
                                        color: active ? cyan : textMain
                                        font.pixelSize: 18
                                        font.bold: true
                                        horizontalAlignment: Text.AlignHCenter
                                        width: parent.width
                                    }
                                    Text {
                                        text: modelData.desc
                                        color: textMuted
                                        font.pixelSize: 12
                                        wrapMode: Text.WordWrap
                                        horizontalAlignment: Text.AlignHCenter
                                        width: parent.width
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.setPowerProfile(modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

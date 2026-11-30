import QtQuick

Item {
    id: root
    width: 290
    height: 580

    property bool scrcpyAvailable: false
    property bool adbConnected: false
    property string deviceName: "Sin dispositivo"
    property int batteryLevel: 0
    property string connectionMode: "Wi-Fi Bridge"
    property int wsClients: 0
    property string hostIp: "127.0.0.1"
    property int hostPort: 8765
    property string pinCode: "0000"
    signal launchMirrorClicked()
    signal ringPhoneClicked()
    signal vibratePhoneClicked()

    Rectangle {
        anchors.fill: parent
        radius: 38
        color: "#06070a"
        border.color: Qt.rgba(1, 1, 1, 0.12)
        border.width: 2

        // Notch / Pill
        Rectangle {
            width: 84
            height: 22
            radius: 11
            color: "#000000"
            anchors.top: parent.top
            anchors.topMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            z: 5
            Row {
                anchors.centerIn: parent
                spacing: 8
                Rectangle { width: 6; height: 6; radius: 3; color: "#18181b"; anchors.verticalCenter: parent.verticalCenter }
                Rectangle { width: 28; height: 4; radius: 2; color: "#18181b"; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        // Inner screen
        Rectangle {
            anchors.fill: parent
            anchors.margins: 10
            radius: 30
            color: "#0a0b0f"
            border.color: Qt.rgba(1, 1, 1, 0.05)
            border.width: 1
            clip: true

            Column {
                anchors.fill: parent
                anchors.topMargin: 38
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.bottomMargin: 18
                spacing: 14

                // Phone status bar
                Row {
                    width: parent.width
                    height: 18
                    Text {
                        text: Qt.formatTime(new Date(), "hh:mm")
                        color: "#f4f4f5"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Item { width: parent.width - 110; height: 1 }
                    Row {
                        spacing: 6
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            width: 6; height: 6; radius: 3
                            color: (root.adbConnected || root.wsClients > 0) ? "#34d399" : "#71717a"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: root.adbConnected ? (root.batteryLevel + "%") : (root.wsClients > 0 ? "WS" : "IDLE")
                            color: "#a1a1aa"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                // Device card inside phone
                Rectangle {
                    width: parent.width
                    height: 132
                    radius: 14
                    color: Qt.rgba(1, 1, 1, 0.025)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    Column {
                        anchors.centerIn: parent
                        spacing: 8
                        width: parent.width - 24

                        Canvas {
                            width: 34; height: 34
                            anchors.horizontalCenter: parent.horizontalCenter
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = (root.adbConnected || root.wsClients > 0) ? "#34d399" : "#f4f4f5";
                                ctx.lineWidth = 1.75;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.roundedRect(9, 4, 16, 26, 3, 3);
                                ctx.stroke();
                                ctx.beginPath();
                                ctx.moveTo(15, 26);
                                ctx.lineTo(19, 26);
                                ctx.stroke();
                            }
                        }

                        Text {
                            text: root.adbConnected || root.wsClients > 0 ? root.deviceName : "Esperando enlace móvil"
                            color: "#f4f4f5"
                            font.family: "Inter"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            width: parent.width
                        }

                        Text {
                            text: root.adbConnected
                                ? "USB / ADB activo — listo para scrcpy"
                                : (root.wsClients > 0 ? "Sesión Wi-Fi Direct activa" : "Escanea el QR o ingresa el PIN")
                            color: "#71717a"
                            font.family: "Inter"
                            font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            width: parent.width
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // Quick telemetry rows inside phone screen
                Rectangle {
                    width: parent.width
                    height: 136
                    radius: 14
                    color: Qt.rgba(1, 1, 1, 0.02)
                    border.color: Qt.rgba(1, 1, 1, 0.07)
                    border.width: 1

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Row {
                            width: parent.width
                            Text { text: "ENDPOINT"; color: "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 10; width: 72 }
                            Text { text: root.hostIp + ":" + root.hostPort; color: "#f4f4f5"; font.family: "JetBrains Mono"; font.pixelSize: 11; horizontalAlignment: Text.AlignRight; width: parent.width - 72 }
                        }
                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                        Row {
                            width: parent.width
                            Text { text: "PIN LOCAL"; color: "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 10; width: 72 }
                            Text { text: root.pinCode; color: "#f4f4f5"; font.family: "JetBrains Mono"; font.pixelSize: 12; font.weight: Font.Bold; horizontalAlignment: Text.AlignRight; width: parent.width - 72 }
                        }
                        Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                        Row {
                            width: parent.width
                            Text { text: "TRANSPORTE"; color: "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 10; width: 82 }
                            Text { text: root.connectionMode; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11; horizontalAlignment: Text.AlignRight; width: parent.width - 82 }
                        }
                    }
                }

                // Quick actions inside PhoneFrame
                Row {
                    width: parent.width
                    spacing: 8
                    Rectangle {
                        width: (parent.width - 8) / 2
                        height: 36
                        radius: 10
                        color: Qt.rgba(52/255, 211/255, 153/255, 0.12)
                        border.color: Qt.rgba(52/255, 211/255, 153/255, 0.35)
                        border.width: 1
                        Text { anchors.centerIn: parent; text: "Sonar"; color: "#34d399"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Medium }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.ringPhoneClicked() }
                    }
                    Rectangle {
                        width: (parent.width - 8) / 2
                        height: 36
                        radius: 10
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.color: Qt.rgba(1, 1, 1, 0.1)
                        border.width: 1
                        Text { anchors.centerIn: parent; text: "Vibrar"; color: "#e4e4e7"; font.family: "Inter"; font.pixelSize: 11 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.vibratePhoneClicked() }
                    }
                }

                // Launch Mirror Button
                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 19
                    color: (root.scrcpyAvailable && root.adbConnected) ? "#f4f4f5" : Qt.rgba(1, 1, 1, 0.06)
                    border.color: Qt.rgba(1, 1, 1, 0.12)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.scrcpyAvailable ? "Abrir Espejo (scrcpy)" : "Control por Bridge Wi-Fi"
                        color: (root.scrcpyAvailable && root.adbConnected) ? "#0b0c10" : "#e4e4e7"
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.launchMirrorClicked()
                    }
                }
            }
        }
    }
}

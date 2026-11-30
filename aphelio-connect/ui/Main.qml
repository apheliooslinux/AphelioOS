import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Window {
    id: win
    width: 1080
    height: 700
    minimumWidth: 920
    minimumHeight: 620
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    property int currentTab: 0
    property var navItems: [
        { title: "Celular en PC", key: "phone" },
        { title: "Pasar Archivos", key: "files" },
        { title: "PC desde Celular", key: "remote" },
        { title: "Mensajes", key: "messages" }
    ]

    Rectangle {
        id: rootFrame
        anchors.fill: parent
        radius: 14
        color: "#0b0c10"
        border.color: Qt.rgba(1, 1, 1, 0.08)
        border.width: 1
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Top Window Bar (52px)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                color: "#050608"

                MouseArea {
                    anchors.fill: parent
                    onPressed: win.startSystemMove()
                    onDoubleClicked: {
                        if (win.visibility === Window.Maximized) win.showNormal()
                        else win.showMaximized()
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.07)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 16
                    spacing: 12

                    // Status dot (Emerald only when active)
                    Rectangle {
                        width: 7; height: 7; radius: 3.5
                        color: backend.bridgeOnline ? "#34d399" : "#71717a"
                    }

                    Text {
                        text: "Aphelio Connect"
                        color: "#f4f4f5"
                        font.family: "Inter"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }

                    Text {
                        text: "v2.6"
                        color: "#71717a"
                        font.family: "JetBrains Mono"
                        font.pixelSize: 11
                    }

                    Item { Layout.fillWidth: true }

                    // Inline Telemetry
                    Row {
                        spacing: 14
                        Text {
                            text: backend.connectedDevice !== "" ? backend.connectedDevice : "Sin enlace móvil"
                            color: "#a1a1aa"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 11
                        }
                        Text { text: "/"; color: "#3f3f46"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        Text {
                            text: "IP " + backend.hostIp + ":" + backend.hostPort
                            color: "#a1a1aa"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 11
                        }
                        Text { text: "/"; color: "#3f3f46"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        Text {
                            text: "PIN " + backend.pinCode
                            color: "#f4f4f5"
                            font.family: "JetBrains Mono"
                            font.pixelSize: 11
                        }
                    }

                    Item { Layout.preferredWidth: 12 }

                    // Subtle window buttons
                    Row {
                        spacing: 8
                        Rectangle {
                            width: 26; height: 26; radius: 6
                            color: minHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                            HoverHandler { id: minHover }
                            Canvas {
                                anchors.centerIn: parent; width: 12; height: 12
                                onPaint: {
                                    var ctx = getContext("2d"); ctx.clearRect(0,0,12,12);
                                    ctx.strokeStyle = "#a1a1aa"; ctx.lineWidth = 1.5;
                                    ctx.beginPath(); ctx.moveTo(2, 6); ctx.lineTo(10, 6); ctx.stroke();
                                }
                            }
                            MouseArea { anchors.fill: parent; onClicked: win.showMinimized() }
                        }
                        Rectangle {
                            width: 26; height: 26; radius: 6
                            color: closeHover.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
                            HoverHandler { id: closeHover }
                            Canvas {
                                anchors.centerIn: parent; width: 12; height: 12
                                onPaint: {
                                    var ctx = getContext("2d"); ctx.clearRect(0,0,12,12);
                                    ctx.strokeStyle = "#a1a1aa"; ctx.lineWidth = 1.5;
                                    ctx.beginPath(); ctx.moveTo(2.5, 2.5); ctx.lineTo(9.5, 9.5);
                                    ctx.moveTo(9.5, 2.5); ctx.lineTo(2.5, 9.5); ctx.stroke();
                                }
                            }
                            MouseArea { anchors.fill: parent; onClicked: Qt.quit() }
                        }
                    }
                }
            }

            // Main Body: Sidebar + Content
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Sidebar (232px)
                Rectangle {
                    Layout.preferredWidth: 232
                    Layout.fillHeight: true
                    color: "#07080b"

                    Rectangle {
                        anchors.right: parent.right
                        width: 1
                        height: parent.height
                        color: Qt.rgba(1, 1, 1, 0.07)
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 6

                        Repeater {
                            model: win.navItems
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: 8
                                color: win.currentTab === index
                                    ? Qt.rgba(1, 1, 1, 0.08)
                                    : (navHover.hovered ? Qt.rgba(1, 1, 1, 0.035) : "transparent")

                                HoverHandler { id: navHover }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Canvas {
                                        width: 16; height: 16
                                        property bool active: win.currentTab === index
                                        onActiveChanged: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d");
                                            ctx.clearRect(0, 0, 16, 16);
                                            ctx.strokeStyle = active ? "#f4f4f5" : "#71717a";
                                            ctx.lineWidth = 1.65;
                                            ctx.lineCap = "round";
                                            ctx.lineJoin = "round";
                                            ctx.beginPath();
                                            if (modelData.key === "phone") {
                                                ctx.roundedRect(4, 1.5, 8, 13, 1.8, 1.8);
                                                ctx.moveTo(7, 12.2); ctx.lineTo(9, 12.2);
                                            } else if (modelData.key === "files") {
                                                ctx.moveTo(3, 10.5); ctx.lineTo(3, 13); ctx.lineTo(13, 13); ctx.lineTo(13, 10.5);
                                                ctx.moveTo(8, 2.5); ctx.lineTo(8, 10);
                                                ctx.moveTo(5, 5.5); ctx.lineTo(8, 2.5); ctx.lineTo(11, 5.5);
                                            } else if (modelData.key === "remote") {
                                                ctx.roundedRect(2, 3, 12, 8.5, 1.5, 1.5);
                                                ctx.moveTo(5.5, 14); ctx.lineTo(10.5, 14);
                                                ctx.moveTo(8, 11.5); ctx.lineTo(8, 14);
                                            } else {
                                                ctx.roundedRect(2, 2.5, 12, 9, 2, 2);
                                                ctx.moveTo(5, 11.5); ctx.lineTo(4, 14); ctx.lineTo(8, 11.5);
                                            }
                                            ctx.stroke();
                                        }
                                    }

                                    Text {
                                        text: modelData.title
                                        color: win.currentTab === index ? "#f4f4f5" : "#a1a1aa"
                                        font.family: "Inter"
                                        font.pixelSize: 13
                                        font.weight: win.currentTab === index ? Font.Medium : Font.Normal
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.currentTab = index
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Bottom Bridge Status Box
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 62
                            radius: 10
                            color: Qt.rgba(1, 1, 1, 0.025)
                            border.color: Qt.rgba(1, 1, 1, 0.07)
                            border.width: 1

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.margins: 12
                                spacing: 4

                                Row {
                                    spacing: 6
                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        color: backend.bridgeOnline ? "#34d399" : "#71717a"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: backend.bridgeOnline ? "Bridge Wayland activo" : "Bridge desconectado"
                                        color: "#e4e4e7"
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                }
                                Text {
                                    text: backend.wsClients + " cliente(s) móvil en línea"
                                    color: "#71717a"
                                    font.family: "JetBrains Mono"
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                }

                // Content Area
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // TAB 0: Celular en PC
                    Item {
                        anchors.fill: parent
                        anchors.margins: 32
                        visible: win.currentTab === 0

                        RowLayout {
                            anchors.fill: parent
                            spacing: 36

                            PhoneFrame {
                                Layout.alignment: Qt.AlignVCenter
                                scrcpyAvailable: backend.scrcpyAvailable
                                adbConnected: backend.adbConnected
                                deviceName: backend.connectedDevice !== "" ? backend.connectedDevice : backend.adbDeviceName
                                batteryLevel: backend.adbBattery
                                wsClients: backend.wsClients
                                hostIp: backend.hostIp
                                hostPort: backend.hostPort
                                pinCode: backend.pinCode
                                onLaunchMirrorClicked: backend.launchScrcpy()
                                onRingPhoneClicked: backend.sendPhoneCommand("ring", "")
                                onVibratePhoneClicked: backend.sendPhoneCommand("vibrate", "")
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 20

                                Column {
                                    spacing: 6
                                    Text {
                                        text: "Celular en PC"
                                        color: "#f4f4f5"
                                        font.family: "Inter"
                                        font.pixelSize: 22
                                        font.weight: Font.Medium
                                    }
                                    Text {
                                        text: "La dirección QR se actualiza automáticamente según tu red activa."
                                        color: "#71717a"
                                        font.family: "Inter"
                                        font.pixelSize: 13
                                    }
                                }

                                // Red detectada automáticamente + Túnel HTTPS opcional para redes con aislamiento
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12
                                    Text {
                                        text: backend.tunnelUrl !== "" ? ("Túnel activo: " + backend.tunnelUrl) : ("Red Wi-Fi detectada: " + backend.baseUrl)
                                        color: "#34d399"
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 11
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Rectangle {
                                        height: 28
                                        width: tunLbl.implicitWidth + 24
                                        radius: 14
                                        color: backend.tunnelUrl !== "" ? Qt.rgba(52/255, 211/255, 153/255, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                                        border.width: 1
                                        border.color: backend.tunnelUrl !== "" ? "#34d399" : Qt.rgba(1, 1, 1, 0.14)
                                        Text {
                                            id: tunLbl
                                            anchors.centerIn: parent
                                            text: backend.tunnelUrl !== "" ? "Desactivar Túnel HTTPS" : "Usar Túnel HTTPS (Red Restringida)"
                                            color: backend.tunnelUrl !== "" ? "#34d399" : "#e4e4e7"
                                            font.family: "Inter"; font.pixelSize: 11
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: backend.toggleTunnel(backend.tunnelUrl === "")
                                        }
                                    }
                                }

                                // Dos Códigos QR PNG Reales (nítidos, sin escalado subpíxel)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 14

                                    // QR 1: Vincular / Abrir Control Móvil
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 262
                                        radius: 12
                                        color: Qt.rgba(1, 1, 1, 0.02)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 148
                                                Layout.preferredHeight: 148
                                                Layout.alignment: Qt.AlignHCenter
                                                radius: 10
                                                color: "#ffffff"

                                                Image {
                                                    anchors.fill: parent
                                                    anchors.margins: 6
                                                    source: backend.qrPairImageUrl
                                                    smooth: false
                                                    fillMode: Image.PreserveAspectFit
                                                    cache: false
                                                }
                                            }

                                            Text {
                                                text: "1. Vincular y Controlar"
                                                color: "#f4f4f5"
                                                font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
                                                Layout.alignment: Qt.AlignHCenter
                                            }
                                            Text {
                                                text: backend.baseUrl + "  •  PIN " + backend.pinCode
                                                color: "#a1a1aa"
                                                font.family: "JetBrains Mono"; font.pixelSize: 10
                                                elide: Text.ElideMiddle
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 100; Layout.preferredHeight: 24; radius: 12
                                                Layout.alignment: Qt.AlignHCenter
                                                color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.1)
                                                Text { anchors.centerIn: parent; text: "Copiar Link"; color: "#e4e4e7"; font.family: "Inter"; font.pixelSize: 10 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.setClipboard(backend.baseUrl + "/?pin=" + backend.pinCode) }
                                            }
                                        }
                                    }

                                    // QR 2: Descargar / Instalar App en el Celular
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 262
                                        radius: 12
                                        color: Qt.rgba(1, 1, 1, 0.02)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 148
                                                Layout.preferredHeight: 148
                                                Layout.alignment: Qt.AlignHCenter
                                                radius: 10
                                                color: "#ffffff"

                                                Image {
                                                    anchors.fill: parent
                                                    anchors.margins: 6
                                                    source: backend.qrAppImageUrl
                                                    smooth: false
                                                    fillMode: Image.PreserveAspectFit
                                                    cache: false
                                                }
                                            }

                                            Text {
                                                text: "2. Descargar App Móvil"
                                                color: "#f4f4f5"
                                                font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium
                                                Layout.alignment: Qt.AlignHCenter
                                            }
                                            Text {
                                                text: backend.baseUrl + "/app"
                                                color: "#a1a1aa"
                                                font.family: "JetBrains Mono"; font.pixelSize: 10
                                                elide: Text.ElideMiddle
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 100; Layout.preferredHeight: 24; radius: 12
                                                Layout.alignment: Qt.AlignHCenter
                                                color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.1)
                                                Text { anchors.centerIn: parent; text: "Copiar Link"; color: "#e4e4e7"; font.family: "Inter"; font.pixelSize: 10 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.setClipboard(backend.baseUrl + "/app") }
                                            }
                                        }
                                    }
                                }

                                // Enviar URL directa al navegador del celular
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        radius: 10
                                        color: Qt.rgba(1, 1, 1, 0.03)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1
                                        TextInput {
                                            id: urlToPhone
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: "#f4f4f5"
                                            font.family: "JetBrains Mono"; font.pixelSize: 12
                                            clip: true
                                            Text {
                                                visible: urlToPhone.text.length === 0
                                                text: "Abrir URL en el celular (ej. https://...)"
                                                color: "#71717a"
                                                font.family: "Inter"; font.pixelSize: 12
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: 138; Layout.preferredHeight: 38; radius: 19
                                        color: Qt.rgba(52/255, 211/255, 153/255, 0.14)
                                        border.width: 1; border.color: Qt.rgba(52/255, 211/255, 153/255, 0.4)
                                        Text { anchors.centerIn: parent; text: "Abrir en Celular"; color: "#34d399"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (urlToPhone.text.trim() !== "") {
                                                    backend.sendPhoneCommand("open_url", urlToPhone.text.trim())
                                                    urlToPhone.text = ""
                                                }
                                            }
                                        }
                                    }
                                }

                                // Action Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredHeight: 38
                                        Layout.preferredWidth: 190
                                        radius: 19
                                        color: "#f4f4f5"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Sincronizar Portapapeles"
                                            color: "#0b0c10"
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: backend.refreshAll()
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredHeight: 38
                                        Layout.preferredWidth: 165
                                        radius: 19
                                        color: "transparent"
                                        border.color: Qt.rgba(1, 1, 1, 0.14)
                                        border.width: 1
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Abrir Carpeta Destino"
                                            color: "#e4e4e7"
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: backend.openDownloadFolder()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 1: Pasar Archivos
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 32
                        visible: win.currentTab === 1
                        spacing: 18

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Column {
                                spacing: 4
                                Text { text: "Pasar Archivos Sin Pérdida"; color: "#f4f4f5"; font.family: "Inter"; font.pixelSize: 20; font.weight: Font.Medium }
                                Text { text: "Sincronización bidireccional PC ↔ Celular en ~/Descargas/AphelioConnect/ (SHA-256)"; color: "#71717a"; font.family: "Inter"; font.pixelSize: 12 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 128; Layout.preferredHeight: 36; radius: 18; color: "transparent"; border.color: Qt.rgba(1,1,1,0.14); border.width: 1
                                Text { anchors.centerIn: parent; text: "Abrir Carpeta"; color: "#e4e4e7"; font.family: "Inter"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.openDownloadFolder() }
                            }
                            Rectangle {
                                Layout.preferredWidth: 150; Layout.preferredHeight: 36; radius: 18; color: "#f4f4f5"
                                Text { anchors.centerIn: parent; text: "Enviar al Celular"; color: "#0b0c10"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: filePicker.open() }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.08) }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: backend.filesModel
                            spacing: 0

                            delegate: Rectangle {
                                width: ListView.view.width
                                height: 58
                                color: rowHov.hovered ? Qt.rgba(1, 1, 1, 0.025) : "transparent"
                                HoverHandler { id: rowHov }

                                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    spacing: 14

                                    Rectangle {
                                        width: 38; height: 24; radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.06)
                                        Text {
                                            anchors.centerIn: parent
                                            text: {
                                                var n = modelData.name.toUpperCase();
                                                if (n.endsWith(".MP4") || n.endsWith(".MKV") || n.endsWith(".MOV")) return "VID";
                                                if (n.endsWith(".JPG") || n.endsWith(".JPEG") || n.endsWith(".PNG")) return "IMG";
                                                if (n.endsWith(".PDF")) return "PDF";
                                                return "FILE";
                                            }
                                            color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 10
                                        }
                                    }

                                    Text { text: modelData.name; color: "#f4f4f5"; font.family: "Inter"; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideMiddle }
                                    Text { text: modelData.sizeText; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                    Text { text: modelData.shaShort; color: "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 11 }

                                    Rectangle {
                                        width: 72; height: 28; radius: 14
                                        color: Qt.rgba(52/255, 211/255, 153/255, 0.12)
                                        border.width: 1; border.color: Qt.rgba(52/255, 211/255, 153/255, 0.35)
                                        Text { anchors.centerIn: parent; text: "Abrir"; color: "#34d399"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Medium }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.openSharedFile(modelData.name) }
                                    }

                                    Rectangle {
                                        width: 72; height: 28; radius: 14
                                        color: Qt.rgba(1, 1, 1, 0.04)
                                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.1)
                                        Text { anchors.centerIn: parent; text: "Eliminar"; color: "#a1a1aa"; font.family: "Inter"; font.pixelSize: 11 }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.deleteSharedFile(modelData.name) }
                                    }
                                }
                            }
                        }
                    }

                    // TAB 2: PC desde Celular
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 32
                        visible: win.currentTab === 2
                        spacing: 18

                        Column {
                            spacing: 4
                            Text { text: "PC desde Celular"; color: "#f4f4f5"; font.family: "Inter"; font.pixelSize: 20; font.weight: Font.Medium }
                            Text { text: "Capacidades activas en el demonio Wayland (puerto 8765)"; color: "#71717a"; font.family: "Inter"; font.pixelSize: 12 }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.08) }

                        Column {
                            Layout.fillWidth: true
                            spacing: 0
                            Repeater {
                                model: backend.capabilitiesModel
                                delegate: Rectangle {
                                    width: parent.width
                                    height: 58
                                    color: "transparent"
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                                    RowLayout {
                                        anchors.fill: parent
                                        spacing: 16
                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 3
                                            Text { text: modelData.name; color: "#f4f4f5"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
                                            Text { text: modelData.desc; color: "#71717a"; font.family: "Inter"; font.pixelSize: 11 }
                                        }
                                        Text {
                                            text: modelData.ready ? "DISPONIBLE" : "OPCIONAL"
                                            color: modelData.ready ? "#34d399" : "#71717a"
                                            font.family: "JetBrains Mono"
                                            font.pixelSize: 11
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }

                    // TAB 3: Mensajes & Portapapeles
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 32
                        visible: win.currentTab === 3
                        spacing: 16

                        Column {
                            spacing: 4
                            Text { text: "Mensajes y Portapapeles PC ↔ Celular"; color: "#f4f4f5"; font.family: "Inter"; font.pixelSize: 20; font.weight: Font.Medium }
                            Text { text: "Envía avisos directos al teléfono y sincroniza el portapapeles Wayland"; color: "#71717a"; font.family: "Inter"; font.pixelSize: 12 }
                        }

                        // Enviar mensaje directo al celular
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 40; radius: 10
                                color: Qt.rgba(1, 1, 1, 0.03); border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1
                                TextInput {
                                    id: msgInput
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: "#f4f4f5"; font.family: "Inter"; font.pixelSize: 13; clip: true
                                    onAccepted: {
                                        backend.sendPhoneMessage(msgInput.text)
                                        msgInput.text = ""
                                    }
                                    Text {
                                        visible: msgInput.text.length === 0
                                        text: "Escribe un mensaje o aviso para enviar al celular..."
                                        color: "#71717a"; font.family: "Inter"; font.pixelSize: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 150; Layout.preferredHeight: 40; radius: 20; color: "#f4f4f5"
                                Text { anchors.centerIn: parent; text: "Enviar al Celular"; color: "#0b0c10"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        backend.sendPhoneMessage(msgInput.text)
                                        msgInput.text = ""
                                    }
                                }
                            }
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 150
                            clip: true
                            model: backend.messagesModel
                            spacing: 6
                            delegate: Rectangle {
                                width: ListView.view.width
                                height: 42
                                radius: 8
                                color: Qt.rgba(1, 1, 1, 0.025)
                                border.color: Qt.rgba(1, 1, 1, 0.07); border.width: 1
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                                    Text { text: modelData.sender; color: "#34d399"; font.family: "JetBrains Mono"; font.pixelSize: 11; font.weight: Font.Bold }
                                    Text { text: modelData.text; color: "#f4f4f5"; font.family: "Inter"; font.pixelSize: 12; Layout.fillWidth: true; elide: Text.ElideRight }
                                    Text { text: modelData.time; color: "#71717a"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.08) }

                        Text { text: "Portapapeles Compartido"; color: "#a1a1aa"; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 100
                            radius: 10
                            color: Qt.rgba(1, 1, 1, 0.02)
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1

                            TextArea {
                                id: clipBox
                                anchors.fill: parent
                                anchors.margins: 12
                                text: backend.clipboardText
                                color: "#f4f4f5"
                                font.family: "JetBrains Mono"
                                font.pixelSize: 12
                                wrapMode: TextEdit.Wrap
                                background: Item {}
                            }
                        }

                        Row {
                            spacing: 12
                            Rectangle {
                                width: 170; height: 36; radius: 18; color: "#f4f4f5"
                                Text { anchors.centerIn: parent; text: "Aplicar en PC"; color: "#0b0c10"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.setClipboard(clipBox.text) }
                            }
                            Rectangle {
                                width: 170; height: 36; radius: 18; color: Qt.rgba(52/255, 211/255, 153/255, 0.14); border.color: Qt.rgba(52/255, 211/255, 153/255, 0.4); border.width: 1
                                Text { anchors.centerIn: parent; text: "Enviar al Celular"; color: "#34d399"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.sendPhoneCommand("clipboard", clipBox.text) }
                            }
                            Rectangle {
                                width: 120; height: 36; radius: 18; color: "transparent"; border.color: Qt.rgba(1,1,1,0.14); border.width: 1
                                Text { anchors.centerIn: parent; text: "Leer Actual"; color: "#e4e4e7"; font.family: "Inter"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.refreshAll() }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }
    }

    FileDialog {
        id: filePicker
        title: "Seleccionar archivo para compartir"
        onAccepted: backend.copyFileToShare(selectedFile.toString())
    }
}

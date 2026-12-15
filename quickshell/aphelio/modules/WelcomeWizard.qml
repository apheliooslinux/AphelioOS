import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

FloatingWindow {
    id: welcomeWin

    visible: Theme.welcomeOpen
    title: "Bienvenido — Aphelio OS"
    implicitWidth: 740
    implicitHeight: 530
    minimumSize: Qt.size(660, 480)
    color: "transparent"

    property int step: 0
    property string selectedKbd: "latam"
    property string netStatusText: "Comprobando red..."
    property bool hasWiredConn: false
    property var wifiList: []
    property string selectedSsid: ""
    property string wifiStatusMsg: ""
    property bool hasFprintd: false
    property string fpStatusMsg: ""

    readonly property var stepMeta: [
        { title: "Teclado", icon: "󰌌" },
        { title: "Red Wi-Fi", icon: "󰤨" },
        { title: "Apariencia", icon: "󰏘" },
        { title: "Seguridad", icon: "󰒃" }
    ]

    function finishWizard() {
        Theme.firstBootDone = true;
        Theme.welcomeOpen = false;
        Theme.settingsChanged();
    }

    function applyKeyboardLayout(layout) {
        selectedKbd = layout;
        const vkey = (layout === "latam") ? "la-latin1" : layout;
        const cmd = "mkdir -p \"$HOME/.config/aphelio/labwc\"; "
            + "touch \"$HOME/.config/aphelio/labwc/environment\"; "
            + "grep -v '^XKB_DEFAULT_LAYOUT=' \"$HOME/.config/aphelio/labwc/environment\" > /tmp/.aphelio_env_tmp 2>/dev/null || true; "
            + "echo 'XKB_DEFAULT_LAYOUT=" + layout + "' >> /tmp/.aphelio_env_tmp; "
            + "mv /tmp/.aphelio_env_tmp \"$HOME/.config/aphelio/labwc/environment\"; "
            + "labwc --reconfigure 2>/dev/null || true; "
            + "sudo -n sh -c 'echo KEYMAP=" + vkey + " > /etc/vconsole.conf' 2>/dev/null || true";
        Quickshell.execDetached(["bash", "-c", cmd]);
    }

    Process {
        id: netProbeProc
        command: ["bash", "-c", "nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | head -n 10; echo '---'; nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY dev wifi list 2>/dev/null | head -n 12"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = String(text || "").split("---");
                const devs = (parts[0] || "").trim().split("\n");
                let wired = false;
                let activeConn = "";
                for (let i = 0; i < devs.length; i++) {
                    const cols = devs[i].split(":");
                    if (cols.length >= 3 && cols[1] === "connected") {
                        if (cols[0] === "ethernet") wired = true;
                        activeConn = cols[2];
                    }
                }
                welcomeWin.hasWiredConn = wired;
                welcomeWin.netStatusText = activeConn ? ("Conectado: " + activeConn) : "Sin conexión activa";

                const rawWifi = (parts[1] || "").trim().split("\n");
                const nets = [];
                const seen = {};
                for (let j = 0; j < rawWifi.length; j++) {
                    const line = rawWifi[j].trim();
                    if (!line) continue;
                    const c = line.split(":");
                    if (c.length >= 3) {
                        const ssid = c[1].trim();
                        if (!ssid || seen[ssid]) continue;
                        seen[ssid] = true;
                        nets.push({
                            inUse: c[0] === "*",
                            ssid: ssid,
                            signal: parseInt(c[2]) || 0,
                            sec: (c[3] || "Abierta")
                        });
                    }
                }
                welcomeWin.wifiList = nets;
            }
        }
    }

    Process {
        id: wifiConnectProc
        property string targetSsid: ""
        property string targetPwd: ""
        command: ["bash", "-c", "nmcli dev wifi connect '" + targetSsid.replace(/'/g, "'\\''") + "'" + (targetPwd.length > 0 ? (" password '" + targetPwd.replace(/'/g, "'\\''") + "'") : "") + " 2>&1"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const out = String(text || "").trim();
                welcomeWin.wifiStatusMsg = out.toLowerCase().indexOf("successfully") >= 0
                    ? ("Conectado a " + wifiConnectProc.targetSsid)
                    : (out || "Verifica la contraseña e intenta de nuevo");
                netProbeProc.running = true;
            }
        }
    }

    Process {
        id: fpCheckProc
        command: ["bash", "-c", "command -v fprintd-enroll >/dev/null 2>&1 && echo YES || echo NO"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: welcomeWin.hasFprintd = (String(text || "").trim() === "YES")
        }
    }

    onVisibleChanged: {
        if (visible) {
            step = 0;
            netProbeProc.running = true;
            fpCheckProc.running = true;
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.borderSubtle

        Column {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 18

            // Cabecera + indicadores de paso
            Item {
                width: parent.width
                height: 36

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Rectangle {
                        width: 28; height: 28; radius: 14
                        color: Theme.accentSoft
                        border.width: 1; border.color: Theme.accent
                        Text { anchors.centerIn: parent; text: "A"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Asistente Aphelio OS"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 15
                        font.bold: true
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: welcomeWin.stepMeta
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool isAct: welcomeWin.step === index
                            readonly property bool isDone: welcomeWin.step > index
                            height: 28
                            width: stRow.implicitWidth + 16
                            radius: 14
                            color: isAct ? Theme.accentSoft : (isDone ? Qt.rgba(52/255, 211/255, 153/255, 0.14) : Qt.rgba(1, 1, 1, 0.04))
                            border.width: 1
                            border.color: isAct ? Theme.accent : (isDone ? "#34d399" : Theme.borderSubtle)

                            Row {
                                id: stRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: isDone ? "✓" : modelData.icon
                                    color: isAct ? Theme.accentLight : (isDone ? "#34d399" : Theme.textMuted)
                                    font.family: Theme.fontMono
                                    font.pixelSize: 11
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.title
                                    color: isAct ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: isAct
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: welcomeWin.step = index
                            }
                        }
                    }
                }
            }

            // Contenido del paso activo
            Item {
                width: parent.width
                height: parent.height - 116

                // PASO 0: Bienvenida y Teclado
                Column {
                    visible: welcomeWin.step === 0
                    anchors.fill: parent
                    spacing: 14

                    Row {
                        width: parent.width
                        spacing: 16
                        AphelioEmblem {
                            width: 110; height: 100
                            emblemScale: 0.50
                            showWordmark: false
                        }
                        Column {
                            width: parent.width - 126
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Text {
                                text: "Bienvenido a tu nuevo escritorio Wayland"
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 20
                                font.bold: true
                            }
                            Text {
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: "Configura en menos de un minuto tu distribución de teclado, red Wi-Fi, apariencia y seguridad de bloqueo."
                                color: Theme.textSecondary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }
                        }
                    }

                    Text {
                        text: "Distribución de teclado"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Row {
                        width: parent.width
                        spacing: 12
                        Repeater {
                            model: [
                                { id: "latam", title: "Latinoamérica", sub: "Teclado LATAM (@ en Q / Ñ)" },
                                { id: "es",    title: "España",        sub: "Teclado Español ISO (@ en 2)" },
                                { id: "us",    title: "Inglés (US)",   sub: "ANSI estándar sin Ñ" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isAct: welcomeWin.selectedKbd === modelData.id
                                width: (parent.width - 24) / 3
                                height: 92
                                radius: 18
                                color: isAct ? Theme.accentSoft : Theme.cardBg
                                border.width: isAct ? 1.5 : 1
                                border.color: isAct ? Theme.accent : Theme.borderSubtle

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 20
                                    spacing: 4
                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: modelData.title
                                        color: Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.Wrap
                                        text: modelData.sub
                                        color: Theme.textSecondary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: welcomeWin.applyKeyboardLayout(modelData.id)
                                }
                            }
                        }
                    }
                }

                // PASO 1: Red Wi-Fi
                Column {
                    visible: welcomeWin.step === 1
                    anchors.fill: parent
                    spacing: 12

                    Item {
                        width: parent.width; height: 32
                        Row {
                            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                            Rectangle { width: 8; height: 8; radius: 4; color: welcomeWin.hasWiredConn || welcomeWin.netStatusText.indexOf("Conectado") === 0 ? "#34d399" : "#fbbf24"; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: welcomeWin.netStatusText; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Rectangle {
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            width: 96; height: 28; radius: 14
                            color: Qt.rgba(1, 1, 1, 0.07)
                            border.width: 1; border.color: Theme.borderSubtle
                            Text { anchors.centerIn: parent; text: "󰑐 Escanear"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: netProbeProc.running = true }
                        }
                    }

                    Flickable {
                        width: parent.width
                        height: 205
                        contentHeight: wifiCol.implicitHeight
                        clip: true

                        Column {
                            id: wifiCol
                            width: parent.width
                            spacing: 6

                            Text {
                                visible: welcomeWin.wifiList.length === 0
                                text: welcomeWin.hasWiredConn ? "Red cableada lista. Si además deseas Wi-Fi, pulsa Escanear." : "No se detectaron redes Wi-Fi cercanas."
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                            }

                            Repeater {
                                model: welcomeWin.wifiList
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isSel: welcomeWin.selectedSsid === modelData.ssid
                                    width: parent.width
                                    height: 44
                                    radius: 14
                                    color: isSel ? Theme.accentSoft : Theme.cardBg
                                    border.width: 1
                                    border.color: modelData.inUse ? "#34d399" : (isSel ? Theme.accent : Theme.borderSubtle)

                                    Item {
                                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                                        Row {
                                            anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                            Text { text: "󰤨"; color: modelData.inUse ? "#34d399" : Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                            Text { text: modelData.ssid; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        Text {
                                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                            text: (modelData.inUse ? "Conectada · " : "") + modelData.signal + "%"
                                            color: modelData.inUse ? "#34d399" : Theme.textSecondary
                                            font.family: Theme.fontMono; font.pixelSize: 11
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: welcomeWin.selectedSsid = modelData.ssid
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        visible: welcomeWin.selectedSsid.length > 0
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            width: parent.width - 120
                            height: 38
                            radius: 14
                            color: Qt.rgba(1, 1, 1, 0.05)
                            border.width: 1; border.color: Theme.borderSubtle
                            TextInput {
                                id: wifiPwdInput
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                verticalAlignment: Text.AlignVCenter
                                echoMode: TextInput.Password
                                color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Contraseña para " + welcomeWin.selectedSsid + "..."
                                    color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 12
                                    visible: wifiPwdInput.text.length === 0
                                }
                            }
                        }

                        Rectangle {
                            width: 110; height: 38; radius: 14
                            color: Theme.accent
                            Text { anchors.centerIn: parent; text: "Conectar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    wifiConnectProc.targetSsid = welcomeWin.selectedSsid;
                                    wifiConnectProc.targetPwd = wifiPwdInput.text;
                                    welcomeWin.wifiStatusMsg = "Conectando...";
                                    wifiConnectProc.running = true;
                                }
                            }
                        }
                    }

                    Text {
                        visible: welcomeWin.wifiStatusMsg.length > 0
                        text: welcomeWin.wifiStatusMsg
                        color: Theme.accentLight
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                    }
                }

                // PASO 2: Apariencia y Fondo
                Column {
                    visible: welcomeWin.step === 2
                    anchors.fill: parent
                    spacing: 14

                    Text {
                        text: "Elige tu fondo inicial (puedes cambiarlo luego con Súper + W)"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Row {
                        width: parent.width
                        spacing: 12
                        Repeater {
                            model: [
                                { name: "Eclipse",  path: "/usr/share/aphelio/assets/wallpapers/aphelio-eclipse.jpg" },
                                { name: "Aurora",   path: "/usr/share/aphelio/assets/wallpapers/aphelio-aurora-nocturna.jpg" },
                                { name: "Violet",   path: "/usr/share/aphelio/assets/wallpapers/aphelio-violet-singularity.jpg" },
                                { name: "Emerald",  path: "/usr/share/aphelio/assets/wallpapers/aphelio-emerald-abyss.jpg" }
                            ]
                            delegate: ClippingRectangle {
                                required property var modelData
                                readonly property bool isAct: Theme.currentWallpaper === modelData.path
                                width: (parent.width - 36) / 4
                                height: 148
                                radius: 16
                                color: "#0b1220"
                                border.width: isAct ? 2 : 1
                                border.color: isAct ? Theme.accent : Theme.borderSubtle

                                Image {
                                    anchors.fill: parent
                                    source: "file://" + modelData.path
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                                Rectangle {
                                    anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                                    height: 30; color: Qt.rgba(6/255, 9/255, 16/255, 0.78)
                                    Text { anchors.centerIn: parent; text: modelData.name; color: "#f8fafc"; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: Theme.applyWallpaper(modelData.path)
                                }
                            }
                        }
                    }

                    Text {
                        text: "Color de acento"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Row {
                        spacing: 12
                        Repeater {
                            model: [
                                { c: "#38bdf8", l: "#bae6fd" },
                                { c: "#a855f7", l: "#e9d5ff" },
                                { c: "#f472b6", l: "#fbcfe8" },
                                { c: "#34d399", l: "#a7f3d0" },
                                { c: "#f59e0b", l: "#fde68a" },
                                { c: "#e4e4e7", l: "#ffffff" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isAct: String(Theme.accent).toLowerCase() === modelData.c
                                width: 32; height: 32; radius: 16
                                color: modelData.c
                                border.width: isAct ? 3 : 0
                                border.color: "#ffffff"
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.accent = modelData.c;
                                        Theme.accentLight = modelData.l;
                                        Theme.settingsChanged();
                                    }
                                }
                            }
                        }
                    }
                }

                // PASO 3: Seguridad
                Column {
                    visible: welcomeWin.step === 3
                    anchors.fill: parent
                    spacing: 14

                    Rectangle {
                        width: parent.width; height: 60; radius: 16
                        color: Theme.cardBg; border.width: 1; border.color: Theme.lockOnBoot ? Theme.accent : Theme.borderSubtle
                        Item {
                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                            Column {
                                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                Text { text: "Bloquear pantalla al iniciar sesión"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true }
                                Text { text: "Pide tu contraseña o huella apenas inicia el escritorio"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11 }
                            }
                            Rectangle {
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                width: 46; height: 26; radius: 13
                                color: Theme.lockOnBoot ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                                Rectangle {
                                    width: 20; height: 20; radius: 10
                                    y: 3
                                    x: Theme.lockOnBoot ? 23 : 3
                                    color: "#ffffff"
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { Theme.lockOnBoot = !Theme.lockOnBoot; Theme.settingsChanged(); }
                        }
                    }

                    Text {
                        text: "Bloqueo automático por inactividad"
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Row {
                        spacing: 10
                        Repeater {
                            model: [
                                { sec: 0,   label: "Nunca" },
                                { sec: 180, label: "3 min" },
                                { sec: 300, label: "5 min (Recomendado)" },
                                { sec: 900, label: "15 min" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isAct: Theme.lockIdleTimeoutSec === modelData.sec
                                height: 34; width: itTxt.implicitWidth + 22; radius: 17
                                color: isAct ? Theme.accentSoft : Theme.cardBg
                                border.width: 1; border.color: isAct ? Theme.accent : Theme.borderSubtle
                                Text { id: itTxt; anchors.centerIn: parent; text: modelData.label; color: isAct ? Theme.accentLight : Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: isAct }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.lockIdleTimeoutSec = modelData.sec;
                                        Theme.idleConfigChanged();
                                        Theme.settingsChanged();
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: welcomeWin.hasFprintd
                        width: parent.width; height: 56; radius: 16
                        color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                        Item {
                            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                            Row {
                                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                Text { text: "󰈷"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 18; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: welcomeWin.fpStatusMsg.length > 0 ? welcomeWin.fpStatusMsg : "Lector de huellas detectado"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Rectangle {
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                width: 128; height: 30; radius: 15; color: Theme.accentSoft; border.width: 1; border.color: Theme.accent
                                Text { anchors.centerIn: parent; text: "Registrar huella"; color: Theme.accentLight; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        welcomeWin.fpStatusMsg = "Abriendo terminal para fprintd-enroll...";
                                        Quickshell.execDetached(["kitty", "-e", "bash", "-c", "fprintd-enroll; echo 'Listo, pulsa Enter'; read"]);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Pie de navegación
            Item {
                width: parent.width
                height: 38

                Rectangle {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    width: 84; height: 34; radius: 17
                    color: Qt.rgba(1, 1, 1, 0.05)
                    border.width: 1; border.color: Theme.borderSubtle
                    Text { anchors.centerIn: parent; text: "Omitir"; color: Theme.textSecondary; font.family: Theme.fontSans; font.pixelSize: 12 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: welcomeWin.finishWizard() }
                }

                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Rectangle {
                        visible: welcomeWin.step > 0
                        width: 96; height: 34; radius: 17
                        color: Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1; border.color: Theme.borderSubtle
                        Text { anchors.centerIn: parent; text: "Anterior"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: welcomeWin.step-- }
                    }

                    Rectangle {
                        width: welcomeWin.step === 3 ? 164 : 110
                        height: 34; radius: 17
                        color: Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: welcomeWin.step === 3 ? "Finalizar y empezar" : "Siguiente ›"
                            color: "#090d16"
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (welcomeWin.step < 3) welcomeWin.step++;
                                else welcomeWin.finishWizard();
                            }
                        }
                    }
                }
            }
        }
    }
}

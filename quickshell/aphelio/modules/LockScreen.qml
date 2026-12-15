import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pam
import Quickshell.Wayland
import "../components"
import ".."

PanelWindow {
    id: lockWin

    visible: Theme.locked || Theme.lockEditMode || lockBackdrop.opacity > 0.01

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Theme.locked ? WlrKeyboardFocus.Exclusive : (Theme.lockEditMode ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
    WlrLayershell.namespace: "aphelio-lockscreen"

    property var notifModel: null
    property string errorMsg: ""
    property string pendingPassword: ""
    property string hourMinText: ""
    property string secText: ""
    property string dateText: ""
    property string daySpacedText: "M A R T E S"
    property string fullDateText: ""
    property string sysUptime: "activo"
    property string sysKernel: "linux-aphelio"
    property int sysDiskPct: 0
    property int sysTempVal: 24
    property bool showPassword: false
    property bool authenticating: false
    property string animPhase: "locking"   // "idle" | "locking" | "unlocking"
    property bool backdropVisible: false
    property bool emblemInCenter: true

    readonly property var activePlayer: (Mpris.players.values.length > 0) ? Mpris.players.values[0] : null
    readonly property string mediaLabel: activePlayer ? (activePlayer.trackTitle || "Reproduciendo") : "Sin reproducción activa"
    readonly property string mediaArtist: activePlayer ? (activePlayer.trackArtist || "MPRIS Wayland") : "Ningún reproductor"

    // Paleta suavizada derivada del tema actual (cristal translúcido suave, sin bordes rígidos)
    readonly property color softAccent: Qt.rgba(Theme.accentLight.r * 0.35 + 0.88 * 0.65, Theme.accentLight.g * 0.35 + 0.89 * 0.65, Theme.accentLight.b * 0.35 + 0.92 * 0.65, 1.0)
    readonly property color softAccentDim: Qt.rgba(Theme.accent.r * 0.50 + 0.45 * 0.50, Theme.accent.g * 0.50 + 0.46 * 0.50, Theme.accent.b * 0.50 + 0.50 * 0.50, 0.78)
    readonly property color softGlowBg: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
    readonly property color cardGlassBg: Qt.rgba(14/255 + Theme.accent.r * 0.14, 16/255 + Theme.accent.g * 0.14, 24/255 + Theme.accent.b * 0.17, 0.58)
    readonly property color cardGlassBgBot: Qt.rgba(8/255 + Theme.accent.r * 0.10, 10/255 + Theme.accent.g * 0.10, 16/255 + Theme.accent.b * 0.13, 0.44)
    readonly property color cardGlassBorder: Qt.rgba(Theme.accentLight.r * 0.45 + 0.55, Theme.accentLight.g * 0.45 + 0.55, Theme.accentLight.b * 0.45 + 0.55, 0.14)

    Process {
        id: sysLockProc
        command: ["sh", "-c", "uptime -p | sed 's/^up //'; echo '---'; uname -r; echo '---'; df -h / | awk 'NR==2 {gsub(\"%\",\"\",$5); print $5}'"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = String(text || "").split("---");
                if (parts.length >= 1 && parts[0].trim()) lockWin.sysUptime = parts[0].trim();
                if (parts.length >= 2 && parts[1].trim()) lockWin.sysKernel = parts[1].trim();
                if (parts.length >= 3) {
                    const dp = parseInt(parts[2].trim());
                    if (!isNaN(dp)) lockWin.sysDiskPct = dp;
                }
            }
        }
    }

    FontLoader {
        id: anuratiFont
        source: Qt.resolvedUrl("../assets/fonts/Anurati-Regular.otf")
    }

    Timer {
        interval: 30000
        repeat: true
        running: lockWin.visible
        onTriggered: sysLockProc.running = true
    }

    function tickLock() {
        const n = new Date();
        let h = n.getHours();
        if (!Theme.lockClock24h) {
            h = h % 12;
            if (h === 0) h = 12;
        }
        hourMinText = String(h).padStart(2, "0") + ":" + String(n.getMinutes()).padStart(2, "0");
        secText = String(n.getSeconds()).padStart(2, "0");
        const days = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"];
        const daysAscii = ["DOMINGO", "LUNES", "MARTES", "MIERCOLES", "JUEVES", "VIERNES", "SABADO"];
        const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
        const monthsFull = ["ENERO", "FEBRERO", "MARZO", "ABRIL", "MAYO", "JUNIO", "JULIO", "AGOSTO", "SEPTIEMBRE", "OCTUBRE", "NOVIEMBRE", "DICIEMBRE"];
        daySpacedText = daysAscii[n.getDay()].split("").join(" ");
        fullDateText = n.getDate() + " " + monthsFull[n.getMonth()] + ", " + n.getFullYear();
        dateText = days[n.getDay()] + ", " + n.getDate() + " " + months[n.getMonth()];
        const tm = parseInt(String(Theme.tempStr).replace(/[^0-9]/g, ""));
        if (!isNaN(tm)) sysTempVal = tm;
    }

    function submitPassword() {
        if (authenticating || animPhase === "unlocking") return;
        const candidate = pwdInput.text;
        if (candidate.length === 0) return;
        pwdInput.text = "";
        if (pamCtx.active) pamCtx.abort();
        lockWin.authenticating = true;
        lockWin.pendingPassword = candidate;
        lockWin.errorMsg = "Verificando...";
        pamCtx.start();
    }

    function triggerOrbitalUnlock() {
        if (animPhase === "unlocking") return;
        lockWin.animPhase = "unlocking";
        lockWin.errorMsg = "Sesión desbloqueada";
        // Primero desaparecen las tarjetas (240ms) para que el emblema nunca pase encima de las letras
        unlockEmblemTimer.restart();
    }

    Connections {
        target: Theme
        function onLockEditModeChanged() {
            if (Theme.lockEditMode) {
                lockWin.tickLock();
                lockWin.animPhase = "idle";
                lockWin.backdropVisible = true;
                lockWin.errorMsg = "";
                lockWin.authenticating = false;
            } else if (!Theme.locked) {
                lockWin.backdropVisible = false;
            }
        }
    }

    onVisibleChanged: {
        if (visible) sysLockProc.running = true;
        if (visible && Theme.locked) {
            Theme.lockEditMode = false;
            tickLock();
            errorMsg = "";
            authenticating = false;
            showPassword = false;
            pwdInput.text = "";
            animPhase = "locking";
            emblemInCenter = true;
            backdropVisible = true;
            heroEmblem.playIntroDraw();
            heroEmblem.runPlanetOrbit(780, function() {
                lockWin.emblemInCenter = false;
                lockIntroTimer.restart();
            });
            focusTimer.restart();
        } else if (visible && Theme.lockEditMode) {
            tickLock();
            animPhase = "idle";
            emblemInCenter = false;
            backdropVisible = true;
            errorMsg = "";
            authenticating = false;
        } else if (!visible) {
            if (pamCtx.active) pamCtx.abort();
            if (fpProc.running) fpProc.running = false;
            pendingPassword = "";
            authenticating = false;
            errorMsg = "";
            pwdInput.text = "";
            animPhase = "locking";
            emblemInCenter = true;
            backdropVisible = false;
        }
    }

    Timer {
        id: lockIntroTimer
        interval: 380
        repeat: false
        onTriggered: if (lockWin.animPhase === "locking") lockWin.animPhase = "idle"
    }

    Timer {
        id: unlockEmblemTimer
        interval: 360
        repeat: false
        onTriggered: {
            if (lockWin.animPhase !== "unlocking") return;
            lockWin.emblemInCenter = true;
            heroEmblem.runPlanetOrbit(780, function() {
                lockWin.backdropVisible = false;
                unlockFinishTimer.restart();
            });
        }
    }

    Timer {
        id: unlockFinishTimer
        interval: 560
        repeat: false
        onTriggered: {
            lockWin.animPhase = "idle";
            lockWin.emblemInCenter = false;
            Theme.locked = false;
            Quickshell.execDetached(["touch", "/tmp/.aphelio_session_unlocked"]);
        }
    }

    Timer {
        id: focusTimer
        interval: 150
        repeat: false
        onTriggered: pwdInput.forceActiveFocus()
    }

    Timer {
        id: clearErrorTimer
        interval: 3200
        repeat: false
        onTriggered: lockWin.errorMsg = ""
    }

    Timer {
        interval: 1000
        running: Theme.locked || Theme.lockEditMode
        repeat: true
        onTriggered: lockWin.tickLock()
    }

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: authShakeX; property: "x"; to: -10; duration: 45; easing.type: Easing.OutQuad }
        NumberAnimation { target: authShakeX; property: "x"; to: 10; duration: 60; easing.type: Easing.InOutQuad }
        NumberAnimation { target: authShakeX; property: "x"; to: -6; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: authShakeX; property: "x"; to: 0; duration: 50; easing.type: Easing.InOutQuad }
    }

    // Autenticación biométrica opcional vía fprintd-verify
    Process {
        id: fpProc
        command: ["bash", "-c", "command -v fprintd-verify >/dev/null 2>&1 && timeout 12 fprintd-verify 2>&1 || echo 'NO_FPRINTD'"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!Theme.locked) return;
                if (text.indexOf("verify-match") !== -1) {
                    lockWin.triggerOrbitalUnlock();
                } else if (text.indexOf("NO_FPRINTD") !== -1) {
                    lockWin.errorMsg = "Ingresa tu contraseña (fprintd no configurado)";
                    clearErrorTimer.restart();
                } else {
                    lockWin.errorMsg = "Huella no reconocida";
                    shakeAnim.restart();
                    clearErrorTimer.restart();
                }
            }
        }
    }

    PamContext {
        id: pamCtx
        config: "aphelio-lock"
        configDirectory: Quickshell.shellPath("pam")
        user: Quickshell.env("USER") || "aphelio"

        onResponseRequiredChanged: {
            if (responseRequired && lockWin.pendingPassword.length > 0) {
                const pwd = lockWin.pendingPassword;
                lockWin.pendingPassword = "";
                pamCtx.respond(pwd);
            }
        }

        onCompleted: function(result) {
            lockWin.authenticating = false;
            if (result === PamResult.Success) {
                lockWin.triggerOrbitalUnlock();
            } else {
                lockWin.pendingPassword = "";
                lockWin.errorMsg = "Contraseña incorrecta, intenta de nuevo";
                shakeAnim.restart();
                clearErrorTimer.restart();
                focusTimer.restart();
            }
        }

        onError: function(_err) {
            lockWin.authenticating = false;
            lockWin.pendingPassword = "";
            lockWin.errorMsg = "Error de autenticación PAM";
            shakeAnim.restart();
            clearErrorTimer.restart();
        }
    }

    // Fondo con wallpaper activo de la sesión difuminado + velo oscuro + estrellas sutiles
    Item {
        id: lockBackdrop
        anchors.fill: parent
        opacity: lockWin.backdropVisible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 560; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            color: "#020305"
        }

        Image {
            id: lockWpImg
            anchors.fill: parent
            readonly property string wpPath: Theme.currentWallpaper || ""
            readonly property bool isVideo: /\.(mp4|webm|mkv|mov)$/i.test(wpPath)
            source: (!isVideo && wpPath.length > 0) ? (wpPath.indexOf("file://") === 0 ? wpPath : ("file://" + wpPath)) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            visible: false
        }

        MultiEffect {
            anchors.fill: parent
            source: lockWpImg
            visible: lockWpImg.status === Image.Ready
            blurEnabled: true
            blur: 0.78
            blurMax: 56
            saturation: -0.18
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(5/255, 7/255, 12/255, 0.56)
        }

        // Nebulosas sutiles en azul cósmico oscuro
        Rectangle {
            width: parent.width * 0.55; height: parent.height * 0.55
            x: -parent.width * 0.08; y: -parent.height * 0.08
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(30/255, 58/255, 95/255, 0.22) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Rectangle {
            width: parent.width * 0.55; height: parent.height * 0.55
            x: parent.width * 0.52; y: parent.height * 0.52
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(49/255, 46/255, 129/255, 0.16) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Canvas {
            id: starfieldCanvas
            anchors.fill: parent
            property var stars: []
            property var shooter: null
            property real frameT: 0

            function initStars() {
                const list = [];
                const w = Math.max(1280, width);
                const h = Math.max(720, height);
                for (let i = 0; i < 110; i++) {
                    list.push({
                        x: Math.random() * w,
                        y: Math.random() * h,
                        r: Math.random() * 1.25 + 0.25,
                        baseA: Math.random() * 0.5 + 0.15,
                        speed: Math.random() * 0.03 + 0.008,
                        phase: Math.random() * Math.PI * 2,
                        blueTint: Math.random() > 0.72
                    });
                }
                stars = list;
            }

            Component.onCompleted: initStars()

            Timer {
                interval: 33
                running: lockWin.visible
                repeat: true
                onTriggered: {
                    starfieldCanvas.frameT += 1;
                    if (!starfieldCanvas.shooter && Math.random() < 0.006) {
                        starfieldCanvas.shooter = {
                            x: Math.random() * starfieldCanvas.width * 0.7,
                            y: Math.random() * starfieldCanvas.height * 0.35,
                            vx: 6.5, vy: 3.2, life: 0, maxLife: 40
                        };
                    }
                    if (starfieldCanvas.shooter) {
                        starfieldCanvas.shooter.x += starfieldCanvas.shooter.vx;
                        starfieldCanvas.shooter.y += starfieldCanvas.shooter.vy;
                        starfieldCanvas.shooter.life += 1;
                        if (starfieldCanvas.shooter.life >= starfieldCanvas.shooter.maxLife) {
                            starfieldCanvas.shooter = null;
                        }
                    }
                    starfieldCanvas.requestPaint();
                }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);

                // Arcos astronómicos tenues
                ctx.strokeStyle = "rgba(148, 163, 184, 0.045)";
                ctx.lineWidth = 1;
                const rad = Math.min(width, height);
                ctx.beginPath();
                ctx.arc(width * 0.5, height * 0.45, rad * 0.36, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(width * 0.5, height * 0.45, rad * 0.54, 0.2, Math.PI * 1.4);
                ctx.stroke();

                for (let i = 0; i < stars.length; i++) {
                    const s = stars[i];
                    const alpha = Math.max(0.05, Math.min(0.88, s.baseA + Math.sin(frameT * s.speed + s.phase) * 0.2));
                    ctx.fillStyle = s.blueTint
                        ? Qt.rgba(186/255, 210/255, 245/255, alpha)
                        : Qt.rgba(244/255, 244/255, 245/255, alpha);
                    ctx.beginPath();
                    ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2);
                    ctx.fill();
                }

                if (shooter) {
                    const p = 1.0 - shooter.life / shooter.maxLife;
                    const grad = ctx.createLinearGradient(shooter.x, shooter.y, shooter.x - shooter.vx * 10, shooter.y - shooter.vy * 10);
                    grad.addColorStop(0, "rgba(226, 232, 240, " + (p * 0.55).toFixed(2) + ")");
                    grad.addColorStop(1, "rgba(226, 232, 240, 0)");
                    ctx.strokeStyle = grad;
                    ctx.lineWidth = 1.2;
                    ctx.beginPath();
                    ctx.moveTo(shooter.x, shooter.y);
                    ctx.lineTo(shooter.x - shooter.vx * 10, shooter.y - shooter.vy * 10);
                    ctx.stroke();
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: Theme.locked
        onClicked: pwdInput.forceActiveFocus()
    }

    // Emblema Orbital Hero (Se mueve al centro solo cuando las tarjetas ya están ocultas)
    AphelioEmblem {
        id: heroEmblem
        z: 35
        anchors.horizontalCenter: parent.horizontalCenter
        y: lockWin.emblemInCenter
            ? (parent.height * 0.45 - height / 2)
            : Math.max(48, bentoRow.y - height * 0.82)
        emblemScale: lockWin.emblemInCenter ? 1.12 : 0.58
        opacity: lockWin.backdropVisible ? 1.0 : 0.0
        Behavior on y { NumberAnimation { duration: 640; easing.type: Easing.OutCubic } }
        Behavior on emblemScale { NumberAnimation { duration: 640; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 540; easing.type: Easing.OutCubic } }
    }

    // Cabecera superior estilo Bento (Pill Izquierda + Controles Energía Derecha)
    Item {
        visible: Theme.lockShowTopPill
        z: 40
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 18
        anchors.leftMargin: 32
        anchors.rightMargin: 32
        height: 32
        opacity: ((Theme.locked && lockWin.animPhase === "idle") || Theme.lockEditMode) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            width: topLeftRow.implicitWidth + 24
            radius: 15
            color: Qt.rgba(10/255, 12/255, 16/255, 0.84)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)

            Row {
                id: topLeftRow
                anchors.centerIn: parent
                spacing: 8
                Rectangle { width: 6; height: 6; radius: 3; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "APHELIO OS"; color: "#f4f4f5"; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "·"; color: "#52525b"; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "Wayland Lock"; color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Row {
            visible: Theme.lockShowPower
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Repeater {
                model: [
                    { icon: "󰤄", label: "Suspender", cmd: "systemctl suspend", hovCol: "#38bdf8" },
                    { icon: "󰜉", label: "Reiniciar", cmd: "systemctl reboot", hovCol: "#fbbf24" },
                    { icon: "󰐥", label: "Apagar", cmd: "systemctl poweroff", hovCol: "#fb7185" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    height: 30
                    width: pwrLblRow.implicitWidth + 20
                    radius: 15
                    color: pwrHov.hovered
                        ? Qt.rgba(1, 1, 1, 0.14)
                        : lockWin.cardGlassBg
                    border.width: 1
                    border.color: pwrHov.hovered ? modelData.hovCol : lockWin.cardGlassBorder
                    scale: pwrHov.hovered ? 1.03 : 1.0
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    Row {
                        id: pwrLblRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.icon
                            color: pwrHov.hovered ? modelData.hovCol : lockWin.softAccent
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            color: pwrHov.hovered ? "#ffffff" : "#d4d4d8"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    HoverHandler { id: pwrHov }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["sh", "-c", modelData.cmd])
                    }
                }
            }
        }
    }

    // Barra flotante del Editor Visual de Bloqueo
    Rectangle {
        visible: Theme.lockEditMode
        z: 60
        anchors.top: parent.top
        anchors.topMargin: 16
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 32, lockEdRow.implicitWidth + 28)
        height: 46
        radius: 23
        color: Qt.rgba(10/255, 12/255, 16/255, 0.94)
        border.width: 1.5
        border.color: "#34d399"

        Row {
            id: lockEdRow
            anchors.centerIn: parent
            spacing: 8
            Text { anchors.verticalCenter: parent.verticalCenter; text: "󰏫 Editor Bloqueo:"; color: "#f7f2e6"; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
            Repeater {
                model: [
                    { key: "topPill", label: "Cabecera" },
                    { key: "clock",   label: "Reloj" },
                    { key: "tel",     label: "Sistema" },
                    { key: "media",   label: "Media" },
                    { key: "quote",   label: "Firma" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool on: {
                        if (modelData.key === "topPill") return Theme.lockShowTopPill;
                        if (modelData.key === "clock") return Theme.lockShowClock;
                        if (modelData.key === "tel") return Theme.lockShowTelemetry;
                        if (modelData.key === "media") return Theme.lockShowMedia;
                        return Theme.lockShowQuote;
                    }
                    anchors.verticalCenter: parent.verticalCenter
                    width: chLbl.implicitWidth + 14; height: 26; radius: 13
                    color: on ? Qt.rgba(52/255, 211/255, 153/255, 0.16) : Qt.rgba(1, 1, 1, 0.05)
                    border.width: 1; border.color: on ? "#34d399" : Qt.rgba(1, 1, 1, 0.12)
                    Text { id: chLbl; anchors.centerIn: parent; text: (on ? "✓ " : "+ ") + modelData.label; color: on ? "#34d399" : "#a1a1aa"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.key === "topPill") Theme.lockShowTopPill = !Theme.lockShowTopPill;
                            else if (modelData.key === "clock") Theme.lockShowClock = !Theme.lockShowClock;
                            else if (modelData.key === "tel") Theme.lockShowTelemetry = !Theme.lockShowTelemetry;
                            else if (modelData.key === "media") Theme.lockShowMedia = !Theme.lockShowMedia;
                            else Theme.lockShowQuote = !Theme.lockShowQuote;
                            Theme.settingsChanged();
                        }
                    }
                }
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: svLockTxt.implicitWidth + 18; height: 26; radius: 13; color: "#34d399"
                Text { id: svLockTxt; anchors.centerIn: parent; text: "Guardar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Theme.lockEditMode = false; Theme.settingsChanged(); } }
            }
        }
    }

    // Contenedor Principal Bento 3 Columnas (Cero solapamientos)
    Item {
        id: lockCanvas
        anchors.fill: parent
        focus: Theme.lockEditMode
        Keys.onEscapePressed: if (Theme.lockEditMode) { Theme.lockEditMode = false; Theme.settingsChanged(); }

        Row {
            id: bentoRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: (lockWin.animPhase === "locking" || lockWin.animPhase === "unlocking") ? 8 : 24
            spacing: 22
            scale: (lockWin.animPhase === "locking" || lockWin.animPhase === "unlocking") ? 0.96 : 1.0
            opacity: (lockWin.animPhase === "locking" || lockWin.animPhase === "unlocking") ? 0.0 : 1.0
            Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            // ─── COLUMNA IZQUIERDA: Clima + apheliofetch + Now Playing ───
            Column {
                width: 300
                spacing: 12
                anchors.verticalCenter: parent.verticalCenter

                // 1) Tarjeta Clima / Sensores térmicos
                Rectangle {
                    width: parent.width
                    height: 76
                    radius: 24
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: lockWin.cardGlassBg }
                        GradientStop { position: 1.0; color: lockWin.cardGlassBgBot }
                    }
                    border.width: 1
                    border.color: lockWin.cardGlassBorder

                    Row {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Rectangle {
                            width: 44; height: 44; radius: 14
                            anchors.verticalCenter: parent.verticalCenter
                            color: lockWin.softGlowBg
                            border.width: 1; border.color: Qt.rgba(lockWin.softAccent.r, lockWin.softAccent.g, lockWin.softAccent.b, 0.22)
                            Text { anchors.centerIn: parent; text: "󰖐"; color: lockWin.softAccent; font.family: Theme.fontMono; font.pixelSize: 20 }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text { text: "Clima · Wayland"; color: lockWin.softAccent; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                            Text { text: Theme.tempStr + " · Sensores"; color: "#f4f4f5"; font.family: Theme.fontSans; font.pixelSize: 14; font.bold: true }
                            Text { text: "Perfil: " + Theme.powerProfile; color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 10 }
                        }
                    }
                }

                // 2) Tarjeta apheliofetch.sh + Selector de Acento en vivo
                Rectangle {
                    width: parent.width
                    height: 174
                    radius: 24
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: lockWin.cardGlassBg }
                        GradientStop { position: 1.0; color: lockWin.cardGlassBgBot }
                    }
                    border.width: 1
                    border.color: lockWin.cardGlassBorder

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        // Cabecera fetch
                        Item {
                            width: parent.width; height: 18
                            Row {
                                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                Rectangle { width: 7; height: 7; radius: 4; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "apheliofetch.sh"; color: "#f4f4f5"; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: "v1.0.45"; color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10 }
                        }

                        // Cuerpo logo + stats reales
                        Row {
                            width: parent.width; spacing: 12
                            Rectangle {
                                width: 52; height: 52; radius: 14
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.rgba(1, 1, 1, 0.04)
                                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09)
                                Text { anchors.centerIn: parent; text: "󰣇"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 24 }
                            }

                            Column {
                                width: parent.width - 64
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                Text { width: parent.width; elide: Text.ElideRight; text: "WM   : labwc Wayland"; color: "#e4e4e7"; font.family: Theme.fontMono; font.pixelSize: 10 }
                                Text { width: parent.width; elide: Text.ElideRight; text: "USER : " + (Quickshell.env("USER") || "aphelio"); color: "#e4e4e7"; font.family: Theme.fontMono; font.pixelSize: 10 }
                                Text { width: parent.width; elide: Text.ElideRight; text: "UP   : " + lockWin.sysUptime; color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 10 }
                                Text { width: parent.width; elide: Text.ElideRight; text: "BATT : " + Theme.batteryPct + "%"; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 10 }
                            }
                        }

                        // Indicador de paleta del tema activo (solo lectura mientras está bloqueado)
                        Item {
                            width: parent.width; height: 24
                            Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: "Paleta:"; color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 10 }
                            Row {
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                                Repeater {
                                    model: [Theme.accent, Theme.accentLight, lockWin.softAccent, lockWin.softAccentDim]
                                    delegate: Rectangle {
                                        required property color modelData
                                        width: 14; height: 14; radius: 7
                                        color: modelData
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.25)
                                    }
                                }
                            }
                        }
                    }
                }

                // 3) Tarjeta Now Playing (MPRIS2 real)
                Rectangle {
                    visible: Theme.lockShowMedia
                    width: parent.width
                    height: 94
                    radius: 24
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: lockWin.cardGlassBg }
                        GradientStop { position: 1.0; color: lockWin.cardGlassBgBot }
                    }
                    border.width: 1
                    border.color: lockWin.cardGlassBorder

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        Row {
                            width: parent.width; spacing: 10
                            Rectangle {
                                width: 42; height: 42; radius: 12
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                border.width: 1; border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.30)
                                Text { anchors.centerIn: parent; text: "󰎈"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 18 }
                            }

                            Column {
                                width: parent.width - 144
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text { text: "Now playing"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 10 }
                                Text { width: parent.width; elide: Text.ElideRight; text: lockWin.mediaLabel; color: "#f4f4f5"; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true }
                                Text { width: parent.width; elide: Text.ElideRight; text: lockWin.mediaArtist; color: "#a1a1aa"; font.family: Theme.fontSans; font.pixelSize: 10 }
                            }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                Rectangle {
                                    width: 26; height: 26; radius: 13
                                    color: prevHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                    Text { anchors.centerIn: parent; text: "󰒮"; color: "#e4e4e7"; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    HoverHandler { id: prevHov }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (lockWin.activePlayer) lockWin.activePlayer.previous() }
                                }
                                Rectangle {
                                    width: 30; height: 30; radius: 15
                                    color: Qt.rgba(lockWin.softAccent.r, lockWin.softAccent.g, lockWin.softAccent.b, 0.20)
                                    border.width: 1; border.color: Qt.rgba(lockWin.softAccent.r, lockWin.softAccent.g, lockWin.softAccent.b, 0.36)
                                    Text {
                                        anchors.centerIn: parent
                                        text: (lockWin.activePlayer && lockWin.activePlayer.playbackState === MprisPlaybackState.Playing) ? "󰏤" : "󰐊"
                                        color: "#f4f4f5"; font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (lockWin.activePlayer) lockWin.activePlayer.togglePlaying() }
                                }
                                Rectangle {
                                    width: 26; height: 26; radius: 13
                                    color: nextHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                    Text { anchors.centerIn: parent; text: "󰒭"; color: "#e4e4e7"; font.family: Theme.fontMono; font.pixelSize: 12 }
                                    HoverHandler { id: nextHov }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (lockWin.activePlayer) lockWin.activePlayer.next() }
                                }
                            }
                        }

                        // Barra de progreso sutil
                        Rectangle {
                            width: parent.width; height: 3; radius: 2; color: Qt.rgba(1, 1, 1, 0.08)
                            Rectangle {
                                height: parent.height; radius: 2; color: Theme.accent
                                width: (lockWin.activePlayer && lockWin.activePlayer.length > 0)
                                    ? Math.min(parent.width, parent.width * (lockWin.activePlayer.position / lockWin.activePlayer.length))
                                    : (lockWin.activePlayer ? parent.width * 0.35 : 0)
                            }
                        }
                    }
                }
            }

            // ─── COLUMNA CENTRAL: Día + Fecha + Reloj + Tarjeta Auth ───
            Column {
                width: 400
                spacing: 14
                anchors.verticalCenter: parent.verticalCenter

                // Bloque Día / Fecha / Hora (sin ningún solapamiento)
                Column {
                    visible: Theme.lockShowClock
                    width: parent.width
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: lockWin.daySpacedText
                        color: "#f4f4f5"
                        font.family: anuratiFont.status === FontLoader.Ready ? anuratiFont.name : Theme.fontSans
                        font.pixelSize: 40
                        font.letterSpacing: 10
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: lockWin.fullDateText
                        color: "#a1a1aa"
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.letterSpacing: 1
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "—  " + (Theme.lockShowSeconds ? (lockWin.hourMinText + ":" + lockWin.secText) : lockWin.hourMinText) + "  —"
                        color: "#f4f4f5"
                        font.family: Theme.fontMono
                        font.pixelSize: 24
                        font.bold: true
                    }
                }

                // Tarjeta Auth Cristal Obsidiana
                Rectangle {
                    id: authCard
                    width: parent.width
                    height: 226
                    scale: Theme.lockAuthScale
                    transform: Translate { id: authShakeX; x: 0 }
                    radius: 28
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: lockWin.cardGlassBg }
                        GradientStop { position: 1.0; color: lockWin.cardGlassBgBot }
                    }
                    border.width: 1
                    border.color: lockWin.errorMsg.length > 0 && !lockWin.authenticating && lockWin.animPhase !== "unlocking"
                        ? "#f43f5e"
                        : lockWin.cardGlassBorder

                    Column {
                        anchors.fill: parent
                        anchors.margins: 22
                        spacing: 12

                        Column {
                            width: parent.width
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: lockWin.animPhase === "unlocking" ? "SESIÓN DESBLOQUEADA" : "SESIÓN WAYLAND BLOQUEADA"
                                color: lockWin.animPhase === "unlocking" ? "#6ee7b7" : lockWin.softAccent
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.letterSpacing: 2
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Bienvenido, " + (Quickshell.env("USER") || "aphelio")
                                color: "#f4f4f5"
                                font.family: Theme.fontSans
                                font.pixelSize: 18
                                font.bold: true
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: lockWin.errorMsg.length > 0 ? lockWin.errorMsg : ("Kernel " + lockWin.sysKernel + " · Wayland")
                                color: lockWin.animPhase === "unlocking" ? "#34d399" : (lockWin.errorMsg.length > 0 ? "#fda4af" : "#a1a1aa")
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                        }

                        // Campo de contraseña pill
                        Rectangle {
                            width: parent.width
                            height: 44
                            radius: 22
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.width: 1
                            border.color: pwdInput.activeFocus
                                ? Qt.rgba(lockWin.softAccent.r, lockWin.softAccent.g, lockWin.softAccent.b, 0.26)
                                : Qt.rgba(1, 1, 1, 0.10)

                            Text {
                                id: lockGlyph
                                anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
                                text: "󰌆"; color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 13
                            }

                            TextInput {
                                id: pwdInput
                                anchors.left: lockGlyph.right; anchors.leftMargin: 10
                                anchors.right: enterBtn.left; anchors.rightMargin: 8
                                anchors.top: parent.top; anchors.bottom: parent.bottom
                                verticalAlignment: Text.AlignVCenter
                                echoMode: TextInput.Password
                                color: "transparent"
                                cursorVisible: false
                                cursorDelegate: Item { width: 0; height: 0 }
                                selectionColor: "transparent"
                                selectedTextColor: "transparent"
                                font.family: Theme.fontSans; font.pixelSize: 12
                                focus: true; clip: true
                                onAccepted: lockWin.submitPassword()

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Contraseña..."
                                    color: "#71717a"; font.family: Theme.fontSans; font.pixelSize: 12
                                    visible: pwdInput.text.length === 0
                                }
                            }

                            // Estrellas animadas por cada carácter escrito
                            Row {
                                id: starDotsRow
                                anchors.left: lockGlyph.right; anchors.leftMargin: 10
                                anchors.right: enterBtn.left; anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                clip: true

                                Repeater {
                                    model: pwdInput.text.length
                                    delegate: Item {
                                        id: starDot
                                        required property int index
                                        width: 14; height: 18
                                        anchors.verticalCenter: parent.verticalCenter

                                        Canvas {
                                            id: starCanvas
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            property real morph: 0.0
                                            property color starColor: lockWin.softAccent
                                            onMorphChanged: requestPaint()
                                            onStarColorChanged: requestPaint()

                                            Component.onCompleted: {
                                                spawnAnim.start();
                                            }

                                            ParallelAnimation {
                                                id: spawnAnim
                                                NumberAnimation { target: starCanvas; property: "morph"; from: 0.0; to: 1.0; duration: 340; easing.type: Easing.OutBack }
                                                NumberAnimation { target: starCanvas; property: "rotation"; from: -45; to: 0; duration: 360; easing.type: Easing.OutCubic }
                                                SequentialAnimation {
                                                    NumberAnimation { target: starCanvas; property: "scale"; from: 0.5; to: 1.32; duration: 170; easing.type: Easing.OutQuad }
                                                    NumberAnimation { target: starCanvas; property: "scale"; from: 1.32; to: 1.0; duration: 190; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            SequentialAnimation on opacity {
                                                running: lockWin.visible
                                                loops: Animation.Infinite
                                                NumberAnimation { from: 1.0; to: 0.65; duration: 900 + (starDot.index % 4) * 180; easing.type: Easing.InOutSine }
                                                NumberAnimation { from: 0.65; to: 1.0; duration: 900 + (starDot.index % 4) * 180; easing.type: Easing.InOutSine }
                                            }

                                            onPaint: {
                                                var ctx = getContext("2d");
                                                ctx.clearRect(0, 0, width, height);
                                                var cx = width / 2;
                                                var cy = height / 2;
                                                var outerR = 3.2 + morph * 3.3;
                                                var innerR = 3.2 - morph * 1.9;
                                                ctx.fillStyle = String(starColor);
                                                ctx.beginPath();
                                                for (var i = 0; i < 8; i++) {
                                                    var r = (i % 2 === 0) ? outerR : innerR;
                                                    var a = (i * Math.PI / 4) - Math.PI / 2;
                                                    var px = cx + Math.cos(a) * r;
                                                    var py = cy + Math.sin(a) * r;
                                                    if (i === 0) ctx.moveTo(px, py);
                                                    else ctx.lineTo(px, py);
                                                }
                                                ctx.closePath();
                                                ctx.fill();
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 2; height: 15; radius: 1
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Theme.accentLight
                                    visible: pwdInput.activeFocus
                                    SequentialAnimation on opacity {
                                        running: pwdInput.activeFocus && lockWin.visible
                                        loops: Animation.Infinite
                                        NumberAnimation { from: 1.0; to: 0.1; duration: 500 }
                                        NumberAnimation { from: 0.1; to: 1.0; duration: 500 }
                                    }
                                }
                            }

                            Rectangle {
                                id: enterBtn
                                anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter
                                width: 34; height: 34; radius: 17
                                color: Qt.rgba(lockWin.softAccent.r, lockWin.softAccent.g, lockWin.softAccent.b, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(lockWin.softAccent.r, lockWin.softAccent.g, lockWin.softAccent.b, 0.28)
                                Text { anchors.centerIn: parent; text: "›"; color: "#f4f4f5"; font.pixelSize: 18; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockWin.submitPassword() }
                            }
                        }

                        // Botón biométrico fprintd
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 10

                            Rectangle {
                                width: 38; height: 38; radius: 19
                                anchors.verticalCenter: parent.verticalCenter
                                color: fpHov.hovered ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04)
                                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
                                clip: true

                                Text { anchors.centerIn: parent; text: "󰈷"; color: "#e4e4e7"; font.family: Theme.fontMono; font.pixelSize: 18 }

                                Rectangle {
                                    width: parent.width - 8; height: 2; anchors.horizontalCenter: parent.horizontalCenter
                                    color: Theme.accentLight; opacity: 0.85
                                    SequentialAnimation on y {
                                        running: lockWin.visible
                                        loops: Animation.Infinite
                                        NumberAnimation { from: 6; to: 30; duration: 950; easing.type: Easing.InOutQuad }
                                        NumberAnimation { from: 30; to: 6; duration: 950; easing.type: Easing.InOutQuad }
                                    }
                                }

                                HoverHandler { id: fpHov }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: if (!fpProc.running) { lockWin.errorMsg = "Coloca tu dedo en el lector..."; fpProc.running = true; }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Enter o huella"
                                color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10
                            }
                        }
                    }
                }
            }

            // ─── COLUMNA DERECHA: Anillos 2x2 + Notificaciones ───
            Column {
                width: 300
                spacing: 12
                anchors.verticalCenter: parent.verticalCenter

                // 1) Cuadrícula 2x2 de medidores circulares reales
                Grid {
                    visible: Theme.lockShowTelemetry
                    width: parent.width
                    columns: 2
                    spacing: 10

                    Repeater {
                        model: [
                            { label: "CPU", valStr: Theme.cpuPct + "%", pct: Math.max(0, Math.min(100, Theme.cpuPct)) / 100.0, icon: "󰍛", col: lockWin.softAccent },
                            { label: "Temp", valStr: Theme.tempStr, pct: Math.max(0.1, Math.min(100, lockWin.sysTempVal)) / 100.0, icon: "󰔏", col: "#e4e4e7" },
                            { label: "RAM", valStr: Theme.ramPct + "%", pct: Math.max(0, Math.min(100, Theme.ramPct)) / 100.0, icon: "󰘚", col: lockWin.softAccentDim },
                            { label: "Disco", valStr: lockWin.sysDiskPct + "%", pct: Math.max(0, Math.min(100, lockWin.sysDiskPct)) / 100.0, icon: "󰋊", col: "#6ee7b7" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: 145
                            height: 108
                            radius: 24
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: lockWin.cardGlassBg }
                                GradientStop { position: 1.0; color: lockWin.cardGlassBgBot }
                            }
                            border.width: 1
                            border.color: lockWin.cardGlassBorder

                            Column {
                                anchors.centerIn: parent
                                spacing: 8

                                Item {
                                    width: 50; height: 50
                                    anchors.horizontalCenter: parent.horizontalCenter

                                    Canvas {
                                        id: ringCanvas
                                        anchors.fill: parent
                                        property real pctVal: modelData.pct
                                        property string strokeCol: String(modelData.col)
                                        onPctValChanged: requestPaint()
                                        onStrokeColChanged: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            var cx = width / 2;
                                            var cy = height / 2;
                                            var r = 20;
                                            ctx.lineWidth = 4;
                                            ctx.lineCap = "round";
                                            ctx.strokeStyle = "rgba(255,255,255,0.10)";
                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                            ctx.stroke();

                                            ctx.strokeStyle = strokeCol;
                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.04, pctVal));
                                            ctx.stroke();
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.icon
                                        color: modelData.col
                                        font.family: Theme.fontMono
                                        font.pixelSize: 15
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label + " · " + modelData.valStr
                                    color: "#e4e4e7"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                }

                // 2) Tarjeta Notificaciones reales
                Rectangle {
                    width: parent.width
                    height: 140
                    radius: 24
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: lockWin.cardGlassBg }
                        GradientStop { position: 1.0; color: lockWin.cardGlassBgBot }
                    }
                    border.width: 1
                    border.color: lockWin.cardGlassBorder

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        Item {
                            width: parent.width; height: 18
                            Row {
                                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                Text { text: "󰂚"; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Notificaciones"; color: "#f4f4f5"; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            Text {
                                visible: lockWin.notifModel && lockWin.notifModel.count > 0
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                text: "Limpiar"; color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (lockWin.notifModel) lockWin.notifModel.clear() }
                            }
                        }

                        Text {
                            visible: !lockWin.notifModel || lockWin.notifModel.count === 0
                            width: parent.width
                            height: 82
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: "Sin notificaciones recientes"
                            color: "#71717a"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                        }

                        Column {
                            visible: lockWin.notifModel && lockWin.notifModel.count > 0
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: lockWin.notifModel ? Math.min(2, lockWin.notifModel.count) : 0
                                delegate: Rectangle {
                                    required property int index
                                    readonly property var itemData: lockWin.notifModel.get(index)
                                    width: parent.width
                                    height: 40
                                    radius: 12
                                    color: Qt.rgba(1, 1, 1, 0.04)
                                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.06)

                                    Column {
                                        anchors.fill: parent; anchors.margins: 7; spacing: 1
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: (itemData && itemData.appName) ? itemData.appName : "Sistema"
                                            color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                        }
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: (itemData && itemData.summary) ? itemData.summary : ""
                                            color: "#d4d4d8"; font.family: Theme.fontSans; font.pixelSize: 10
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Firma opcional inferior
        Text {
            visible: Theme.lockShowQuote
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 42
            text: Theme.lockCustomText
            color: "#a1a1aa"; font.family: Theme.fontSans; font.pixelSize: 11
        }
    }

    // Pie discreto inferior
    Item {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottomMargin: 16
        anchors.leftMargin: 32
        anchors.rightMargin: 32
        height: 20
        opacity: ((Theme.locked && lockWin.animPhase === "idle") || Theme.lockEditMode) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
        Text { anchors.left: parent.left; text: "Wayland Compositor · labwc"; color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10 }
        Text { anchors.right: parent.right; text: (Quickshell.env("USER") || "aphelio") + "@wayland"; color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10 }
    }
}

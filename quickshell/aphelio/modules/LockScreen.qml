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

    property string errorMsg: ""
    property string pendingPassword: ""
    property string hourMinText: ""
    property string secText: ""
    property string dateText: ""
    property bool showPassword: false
    property bool authenticating: false
    property string animPhase: "idle"   // "idle" | "locking" | "unlocking"
    property bool backdropVisible: false

    readonly property var activePlayer: (Mpris.players.values.length > 0) ? Mpris.players.values[0] : null
    readonly property string mediaLabel: activePlayer ? (activePlayer.trackTitle || "Reproduciendo") : "Sin reproducción activa"
    readonly property string mediaArtist: activePlayer ? (activePlayer.trackArtist || "MPRIS Wayland") : "Ningún reproductor"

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
        const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
        dateText = days[n.getDay()] + ", " + n.getDate() + " " + months[n.getMonth()];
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
        lockWin.errorMsg = "Órbita completada...";
        heroEmblem.runPlanetOrbit(1050, function() {
            lockWin.backdropVisible = false;
            unlockFinishTimer.restart();
        });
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
        if (visible && Theme.locked) {
            Theme.lockEditMode = false;
            tickLock();
            errorMsg = "";
            authenticating = false;
            showPassword = false;
            pwdInput.text = "";
            animPhase = "locking";
            backdropVisible = true;
            heroEmblem.playIntroDraw();
            lockIntroTimer.restart();
            focusTimer.restart();
        } else if (visible && Theme.lockEditMode) {
            tickLock();
            animPhase = "idle";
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
            animPhase = "idle";
            backdropVisible = false;
        }
    }

    Timer {
        id: lockIntroTimer
        interval: 420
        repeat: false
        onTriggered: if (lockWin.animPhase === "locking") lockWin.animPhase = "idle"
    }

    Timer {
        id: unlockFinishTimer
        interval: 280
        repeat: false
        onTriggered: {
            lockWin.animPhase = "idle";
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

    // Fondo espacial profundo #020305 + Nebulosas + Campo de Estrellas 60fps
    Item {
        id: lockBackdrop
        anchors.fill: parent
        opacity: lockWin.backdropVisible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            color: "#020305"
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

    // Emblema Orbital Hero (Arranque grande -> Reducción y anclaje superior)
    AphelioEmblem {
        id: heroEmblem
        z: 35
        anchors.horizontalCenter: parent.horizontalCenter
        y: lockWin.animPhase === "locking" ? (parent.height * 0.46 - height / 2) : (parent.height * 0.16 - height / 2)
        emblemScale: lockWin.animPhase === "locking" ? 1.32 : 0.88
        Behavior on y { NumberAnimation { duration: 1050; easing.type: Easing.OutCubic } }
    }

    // Cabecera discreta superior
    Item {
        visible: Theme.lockShowTopPill
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 28
        anchors.leftMargin: 36
        anchors.rightMargin: 36
        height: 24
        opacity: (Theme.locked || Theme.lockEditMode) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 350 } }

        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            Rectangle { width: 6; height: 6; radius: 3; color: "#34d399"; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "APHELIO OS"; color: "#e4e4e7"; font.family: Theme.fontMono; font.pixelSize: 11; font.letterSpacing: 1.5; anchors.verticalCenter: parent.verticalCenter }
            Text { text: "·"; color: "#52525b"; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
            Text { text: lockWin.dateText; color: "#a1a1aa"; font.family: Theme.fontMono; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
        }

        Text {
            visible: Theme.lockShowClock
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: Theme.lockShowSeconds ? (lockWin.hourMinText + ":" + lockWin.secText) : lockWin.hourMinText
            color: "#e4e4e7"
            font.family: Theme.fontMono
            font.pixelSize: 12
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

    // Contenedor Principal (Tarjeta Minimalista Cristal Obsidiana debajo del emblema)
    Item {
        id: lockCanvas
        anchors.fill: parent
        focus: Theme.lockEditMode
        Keys.onEscapePressed: if (Theme.lockEditMode) { Theme.lockEditMode = false; Theme.settingsChanged(); }

        // Tarjeta de Desbloqueo / Login (Cristal Obsidiana exacto del HTML)
        Rectangle {
            id: authCard
            width: 336
            height: 248
            x: Math.max(16, Math.min(lockCanvas.width - width - 16, lockCanvas.width / 2 - width / 2 + Theme.lockAuthX))
            y: Math.max(120, Math.min(lockCanvas.height - height - 54, lockCanvas.height * 0.56 + Theme.lockAuthY))
            scale: Theme.lockAuthScale
            transform: Translate { id: authShakeX; x: 0 }
            radius: 28
            color: Qt.rgba(10/255, 12/255, 16/255, 0.86)
            border.width: 1
            border.color: lockWin.errorMsg.length > 0 && !lockWin.authenticating && lockWin.animPhase !== "unlocking"
                ? "#f43f5e"
                : Qt.rgba(1, 1, 1, 0.08)
            opacity: (lockWin.animPhase === "locking") ? 0.0 : 1.0
            Behavior on opacity { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent; enabled: Theme.lockEditMode; cursorShape: Qt.SizeAllCursor
                property real lx: 0; property real ly: 0
                onPressed: function(m) { const p = mapToItem(lockCanvas, m.x, m.y); lx = p.x; ly = p.y; }
                onPositionChanged: function(m) {
                    if (!pressed) return;
                    const p = mapToItem(lockCanvas, m.x, m.y);
                    Theme.lockAuthX += (p.x - lx); Theme.lockAuthY += (p.y - ly);
                    lx = p.x; ly = p.y;
                }
                onReleased: Theme.settingsChanged()
            }

            Column {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 14

                Column {
                    width: parent.width; spacing: 3
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Quickshell.env("USER") || "aphelio"
                        color: "#f4f4f5"
                        font.family: Theme.fontSans; font.pixelSize: 15; font.weight: Font.Medium
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: lockWin.errorMsg.length > 0 ? lockWin.errorMsg : "Completa la órbita para iniciar sesión"
                        color: lockWin.animPhase === "unlocking" ? "#34d399" : (lockWin.errorMsg.length > 0 ? "#fda4af" : "#a1a1aa")
                        font.family: Theme.fontMono; font.pixelSize: 10
                    }
                }

                // Campo de contraseña pill
                Rectangle {
                    width: parent.width
                    height: 44
                    radius: 22
                    color: Qt.rgba(1, 1, 1, 0.03)
                    border.width: 1
                    border.color: pwdInput.activeFocus ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.09)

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
                        color: "#f4f4f5"; font.family: Theme.fontSans; font.pixelSize: 12
                        focus: true; clip: true
                        onAccepted: lockWin.submitPassword()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Contraseña..."
                            color: "#71717a"; font.family: Theme.fontSans; font.pixelSize: 12
                            visible: pwdInput.text.length === 0
                        }
                    }

                    Rectangle {
                        id: enterBtn
                        anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter
                        width: 34; height: 34; radius: 17
                        color: "#f7f2e6"
                        Text { anchors.centerIn: parent; text: "›"; color: "#090d16"; font.pixelSize: 18; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lockWin.submitPassword() }
                    }
                }

                // Botón biométrico fprintd con línea de escaneo animada
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 44; height: 44; radius: 22
                        color: fpHov.hovered ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.03)
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.1)
                        clip: true

                        Text { anchors.centerIn: parent; text: "󰈷"; color: "#e4e4e7"; font.family: Theme.fontMono; font.pixelSize: 20 }

                        Rectangle {
                            width: parent.width - 8; height: 1.5; anchors.horizontalCenter: parent.horizontalCenter
                            color: "#f7f2e6"; opacity: 0.85
                            SequentialAnimation on y {
                                running: lockWin.visible
                                loops: Animation.Infinite
                                NumberAnimation { from: 6; to: 36; duration: 950; easing.type: Easing.InOutQuad }
                                NumberAnimation { from: 36; to: 6; duration: 950; easing.type: Easing.InOutQuad }
                            }
                        }

                        HoverHandler { id: fpHov }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: if (!fpProc.running) { lockWin.errorMsg = "Coloca tu dedo en el lector..."; fpProc.running = true; }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Enter o huella"
                        color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10
                    }
                }
            }
        }

        // Tarjeta opcional Sistema (izquierda si lockShowTelemetry está activo)
        Rectangle {
            visible: Theme.lockShowTelemetry && Theme.lockEditMode
            width: 210; height: 96
            x: Math.max(16, lockCanvas.width / 2 - 410 + Theme.lockTelX)
            y: Math.max(82, lockCanvas.height * 0.56 + Theme.lockTelY)
            radius: 22
            color: Qt.rgba(10/255, 12/255, 16/255, 0.80)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
            Column {
                anchors.centerIn: parent; spacing: 4
                Text { text: "CPU " + Theme.cpuPct + "%  •  RAM " + Theme.ramPct + "%"; color: "#e4e4e7"; font.family: Theme.fontMono; font.pixelSize: 11 }
                Text { text: Theme.tempStr + "  •  " + Theme.powerProfile; color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10 }
            }
        }

        // Firma opcional inferior
        Text {
            visible: Theme.lockShowQuote
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 52
            text: Theme.lockCustomText
            color: "#a1a1aa"; font.family: Theme.fontSans; font.pixelSize: 12
        }
    }

    // Pie discreto inferior
    Item {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottomMargin: 22
        anchors.leftMargin: 36
        anchors.rightMargin: 36
        height: 20
        Text { anchors.left: parent.left; text: "Wayland Compositor · 144Hz"; color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10 }
        Text { anchors.right: parent.right; text: (Quickshell.env("USER") || "aphelio") + "@wayland"; color: "#71717a"; font.family: Theme.fontMono; font.pixelSize: 10 }
    }
}

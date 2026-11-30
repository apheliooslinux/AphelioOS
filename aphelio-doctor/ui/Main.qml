import QtQuick
import QtQuick.Window

Window {
    id: win
    visible: true
    width: 1024
    height: 680
    minimumWidth: 860
    minimumHeight: 560
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    title: "Aphelio Doctor"

    property string currentTab: "smart" // smart | antivirus | storage | unused | duplicates | speed
    property string dupFilter: "all"  // all | IMG | VID | ARC
    property string toastText: ""
    property int scanPhase: 0         // 0=idle, 1..4=active step
    property bool wasBusy: false
    property bool justCompleted: false

    readonly property color bgObsidian: "#0b0c10"
    readonly property color fgPearl: "#f4f4f5"
    readonly property color fgMuted: "#71717a"
    readonly property color borderSubtle: Qt.rgba(1, 1, 1, 0.08)
    readonly property color emerald: "#34d399"

    function showToast(msg) {
        toastText = msg;
        toastTimer.restart();
    }

    Connections {
        target: doctor
        function onToastRequested(msg) { win.showToast(msg); }
        function onBusyChanged() {
            if (doctor.busy) {
                win.wasBusy = true;
                win.justCompleted = false;
                win.scanPhase = 1;
                phaseTimer.restart();
            } else if (win.wasBusy) {
                win.wasBusy = false;
                phaseTimer.stop();
                win.scanPhase = 4;
                win.justCompleted = true;
                completedTimer.restart();
            }
        }
    }

    Timer {
        id: phaseTimer
        interval: 650
        repeat: true
        onTriggered: {
            if (doctor.busy && win.scanPhase < 4) win.scanPhase += 1;
        }
    }

    Timer {
        id: completedTimer
        interval: 3400
        onTriggered: {
            win.justCompleted = false;
            win.scanPhase = 0;
        }
    }

    Timer {
        id: toastTimer
        interval: 3200
        onTriggered: win.toastText = ""
    }

    component StrokeIcon: Canvas {
        id: ic
        property string kind: "pulse"
        property color strokeCol: "#a1a1aa"
        width: 15
        height: 15
        antialiasing: true
        onKindChanged: requestPaint()
        onStrokeColChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = strokeCol;
            ctx.lineWidth = 1.65;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            const s = width / 24.0;
            ctx.save();
            ctx.scale(s, s);
            ctx.beginPath();
            if (kind === "pulse") {
                ctx.moveTo(2, 12); ctx.lineTo(6, 12); ctx.lineTo(9, 4); ctx.lineTo(15, 20); ctx.lineTo(18, 12); ctx.lineTo(22, 12);
            } else if (kind === "shield") {
                ctx.moveTo(12, 2); ctx.lineTo(20, 5.5); ctx.lineTo(20, 11.5);
                ctx.bezierCurveTo(20, 16.8, 12, 22, 12, 22);
                ctx.bezierCurveTo(12, 22, 4, 16.8, 4, 11.5);
                ctx.lineTo(4, 5.5); ctx.closePath();
            } else if (kind === "disk") {
                ctx.ellipse(3, 3, 18, 6);
                ctx.moveTo(3, 6); ctx.lineTo(3, 18);
                ctx.bezierCurveTo(3, 20.2, 21, 20.2, 21, 18);
                ctx.lineTo(21, 6);
            } else if (kind === "apps") {
                ctx.roundedRect(3, 3, 7, 7, 1.5, 1.5);
                ctx.roundedRect(14, 3, 7, 7, 1.5, 1.5);
                ctx.roundedRect(14, 14, 7, 7, 1.5, 1.5);
                ctx.roundedRect(3, 14, 7, 7, 1.5, 1.5);
            } else if (kind === "dups") {
                ctx.roundedRect(8, 8, 13, 13, 2, 2);
                ctx.moveTo(5, 15); ctx.lineTo(4, 15); ctx.lineTo(2, 13); ctx.lineTo(2, 4); ctx.lineTo(4, 2); ctx.lineTo(13, 2); ctx.lineTo(15, 4);
            } else if (kind === "bolt") {
                ctx.moveTo(13, 2); ctx.lineTo(4, 14); ctx.lineTo(12, 14); ctx.lineTo(11, 22); ctx.lineTo(20, 10); ctx.lineTo(12, 10); ctx.closePath();
            } else if (kind === "min") {
                ctx.moveTo(6, 12); ctx.lineTo(18, 12);
            } else if (kind === "max") {
                ctx.roundedRect(5, 5, 14, 14, 2, 2);
            } else if (kind === "close") {
                ctx.moveTo(6, 6); ctx.lineTo(18, 18);
                ctx.moveTo(18, 6); ctx.lineTo(6, 18);
            }
            ctx.stroke();
            ctx.restore();
        }
    }

    Rectangle {
        id: shellRect
        anchors.fill: parent
        radius: win.visibility === Window.Maximized ? 0 : 22
        color: "#0b0c10"
        border.width: 1
        border.color: win.borderSubtle
        clip: true

        // Lluvia de estrellas por toda la ventana cuando analiza u optimiza
        Canvas {
            id: starfallCanvas
            anchors.fill: parent
            z: 12
            visible: doctor.busy
            property var stars: []

            function initStars() {
                const list = [];
                const w = Math.max(860, width);
                const h = Math.max(560, height);
                for (let i = 0; i < 36; i++) {
                    list.push({
                        x: Math.random() * (w + 220) - 40,
                        y: Math.random() * (h + 80) - 80,
                        len: 20 + Math.random() * 38,
                        speed: 2.2 + Math.random() * 3.2,
                        alpha: 0.20 + Math.random() * 0.55,
                        emerald: (i % 3 === 0)
                    });
                }
                stars = list;
            }

            Component.onCompleted: initStars()
            onVisibleChanged: if (visible) { initStars(); requestPaint(); }

            Timer {
                interval: 32
                running: doctor.busy
                repeat: true
                onTriggered: {
                    const w = Math.max(860, starfallCanvas.width);
                    const h = Math.max(560, starfallCanvas.height);
                    for (let i = 0; i < starfallCanvas.stars.length; i++) {
                        const s = starfallCanvas.stars[i];
                        s.x -= s.speed * 0.85;
                        s.y += s.speed;
                        if (s.y > h + 30 || s.x < -60) {
                            s.x = Math.random() * (w + 220);
                            s.y = -20 - Math.random() * 60;
                        }
                    }
                    starfallCanvas.requestPaint();
                }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const h = Math.max(1, height);
                for (let i = 0; i < stars.length; i++) {
                    const s = stars[i];
                    const fade = Math.max(0.08, 1.0 - (s.y / h) * 0.65);
                    if (fade <= 0.02) continue;
                    const tx = s.x + s.len * 0.85;
                    const ty = s.y - s.len;
                    const grad = ctx.createLinearGradient(s.x, s.y, tx, ty);
                    if (s.emerald) {
                        grad.addColorStop(0, "rgba(52, 211, 153, " + (s.alpha * fade).toFixed(2) + ")");
                        grad.addColorStop(1, "rgba(52, 211, 153, 0)");
                    } else {
                        grad.addColorStop(0, "rgba(244, 244, 245, " + (s.alpha * fade).toFixed(2) + ")");
                        grad.addColorStop(1, "rgba(244, 244, 245, 0)");
                    }
                    ctx.strokeStyle = grad;
                    ctx.lineWidth = 1.4;
                    ctx.lineCap = "round";
                    ctx.beginPath();
                    ctx.moveTo(s.x, s.y);
                    ctx.lineTo(tx, ty);
                    ctx.stroke();

                    // Bright star head
                    ctx.fillStyle = s.emerald
                        ? "rgba(52, 211, 153, " + Math.min(1, s.alpha * fade * 1.3).toFixed(2) + ")"
                        : "rgba(244, 244, 245, " + Math.min(1, s.alpha * fade * 1.3).toFixed(2) + ")";
                    ctx.beginPath();
                    ctx.arc(s.x, s.y, 1.35, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }

        Column {
            anchors.fill: parent
            spacing: 0

            // Header limpio arrastrable
            Item {
                width: parent.width
                height: 50

                MouseArea {
                    anchors.fill: parent
                    anchors.rightMargin: 120
                    onPressed: win.startSystemMove()
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 24
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: win.fgPearl }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Aphelio Doctor"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "v2.6"; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                }

                // Telemetría inline silenciosa
                Row {
                    anchors.centerIn: parent
                    spacing: 16
                    Text { text: "RAM  " + doctor.ramText; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                    Text { text: "/"; color: "#3f3f46"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                    Text { text: "NVMe  " + doctor.diskText; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                }

                // Controles sutiles de ventana
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: minH.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        StrokeIcon { anchors.centerIn: parent; kind: "min"; strokeCol: minH.hovered ? win.fgPearl : win.fgMuted }
                        HoverHandler { id: minH }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.showMinimized() }
                    }
                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: maxH.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        StrokeIcon { anchors.centerIn: parent; kind: "max"; strokeCol: maxH.hovered ? win.fgPearl : win.fgMuted }
                        HoverHandler { id: maxH }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized()
                        }
                    }
                    Rectangle {
                        width: 26; height: 26; radius: 13
                        color: clsH.hovered ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                        StrokeIcon { anchors.centerIn: parent; kind: "close"; strokeCol: clsH.hovered ? win.fgPearl : win.fgMuted }
                        HoverHandler { id: clsH }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                    }
                }

                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.borderSubtle }
            }

            // Cuerpo principal: Sidebar + Workspace
            Row {
                width: parent.width
                height: parent.height - 50

                // Sidebar minimalista
                Item {
                    width: 224
                    height: parent.height

                    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: win.borderSubtle }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 4

                        Repeater {
                            model: [
                                { id: "smart",      ico: "pulse",  label: "General",          badge: doctor.issues.length },
                                { id: "antivirus",  ico: "shield", label: "Seguridad",        badge: doctor.threats.length },
                                { id: "storage",    ico: "disk",   label: "Almacenamiento",   badge: doctor.junkItems.length },
                                { id: "unused",     ico: "apps",   label: "Apps inactivas",   badge: doctor.unusedApps.length },
                                { id: "duplicates", ico: "dups",   label: "Duplicados",       badge: doctor.duplicates.length },
                                { id: "speed",      ico: "bolt",   label: "Memoria & Inicio", badge: "" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool act: win.currentTab === modelData.id
                                width: parent.width
                                height: 36
                                radius: 10
                                color: act ? Qt.rgba(1, 1, 1, 0.08) : (nvH.hovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent")
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    StrokeIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        kind: modelData.ico
                                        strokeCol: act ? win.fgPearl : win.fgMuted
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 46
                                        text: modelData.label
                                        color: act ? win.fgPearl : "#a1a1aa"
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: act ? Font.Medium : Font.Normal
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: modelData.badge !== ""
                                        text: String(modelData.badge)
                                        color: win.fgMuted
                                        font.family: "JetBrains Mono"
                                        font.pixelSize: 10
                                    }
                                }
                                HoverHandler { id: nvH }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.currentTab = modelData.id
                                }
                            }
                        }
                    }

                    // Pie de estado
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 14
                        height: 38
                        radius: 11
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.05)

                        Row {
                            anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: win.emerald }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: doctor.clamavStatus; color: win.fgMuted; font.family: "Inter"; font.pixelSize: 11 }
                        }
                        Text { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: "OK"; color: "#52525b"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                    }
                }

                // Contenido principal
                Flickable {
                    width: parent.width - 224
                    height: parent.height
                    contentWidth: width
                    contentHeight: contentCol.implicitHeight + 56
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: contentCol
                        width: parent.width - 64
                        x: 32
                        y: 28
                        spacing: 24

                        // Banner claro de estado activo o resultado final
                        Rectangle {
                            visible: doctor.busy || doctor.lastResult.length > 0
                            width: parent.width
                            height: 44
                            radius: 12
                            color: doctor.busy ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(52/255, 211/255, 153/255, 0.12)
                            border.width: 1
                            border.color: doctor.busy ? win.borderSubtle : win.emerald

                            Row {
                                anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: win.emerald }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: doctor.busy ? doctor.statusText : doctor.lastResult
                                    color: doctor.busy ? win.fgPearl : win.emerald
                                    font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium
                                }
                            }
                            Rectangle {
                                visible: !doctor.busy && doctor.lastResult.length > 0
                                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                width: 24; height: 24; radius: 12; color: "transparent"
                                StrokeIcon { anchors.centerIn: parent; kind: "close"; width: 12; height: 12; strokeCol: win.emerald }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.clearLastResult() }
                            }
                        }

                        // 1. TAB GENERAL
                        Column {
                            visible: win.currentTab === "smart"
                            width: parent.width
                            spacing: 22

                            // Centered Hero Health Ring & Actions
                            Column {
                                width: parent.width
                                spacing: 14

                                HealthRing {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 172
                                    height: 172
                                    progress: doctor.healthScore
                                    spinning: doctor.busy
                                    ringColor: doctor.healthScore >= 85 ? win.emerald : win.fgPearl
                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 2
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: doctor.busy ? "..." : String(doctor.healthScore)
                                            color: doctor.busy ? win.emerald : win.fgPearl
                                            font.family: "JetBrains Mono"
                                            font.pixelSize: 34
                                            font.weight: Font.Medium
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: doctor.busy ? "OPTIMIZANDO" : "SALUD / 100"
                                            color: doctor.busy ? win.emerald : win.fgMuted
                                            font.family: "JetBrains Mono"
                                            font.pixelSize: 9
                                        }
                                    }
                                }

                                Column {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 4
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: doctor.busy ? "Analizando y optimizando módulos..." : (doctor.healthScore >= 85 ? "Sistema Saludable" : "Optimización Recomendada")
                                        color: win.fgPearl; font.family: "Inter"; font.pixelSize: 20; font.weight: Font.Medium
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: doctor.busy ? doctor.statusText : (win.justCompleted ? "Optimización completada correctamente" : (doctor.issues.length + " puntos detectados en el análisis"))
                                        color: win.justCompleted ? win.emerald : win.fgMuted; font.family: "Inter"; font.pixelSize: 12
                                    }
                                }

                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 10
                                    Rectangle {
                                        width: 154; height: 36; radius: 18
                                        color: optH.hovered ? "#e4e4e7" : win.fgPearl
                                        Text { anchors.centerIn: parent; text: doctor.busy ? "Procesando..." : "Optimizar Todo"; color: "#09090b"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                                        HoverHandler { id: optH }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !doctor.busy; onClicked: doctor.optimizeAll() }
                                    }
                                    Rectangle {
                                        width: 128; height: 36; radius: 18
                                        color: "transparent"
                                        border.width: 1; border.color: win.borderSubtle
                                        Text { anchors.centerIn: parent; text: "Reanalizar"; color: "#a1a1aa"; font.family: "Inter"; font.pixelSize: 12 }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !doctor.busy; onClicked: doctor.scanAll() }
                                    }
                                }
                            }

                            // Paso a paso visual de escaneo / optimización
                            Row {
                                visible: doctor.busy || win.justCompleted
                                width: parent.width
                                spacing: 10
                                Repeater {
                                    model: [
                                        { step: 1, title: "Cachés y Temporales" },
                                        { step: 2, title: "Paquetes y Registros" },
                                        { step: 3, title: "Escudo Heurístico" },
                                        { step: 4, title: "Memoria RAM" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        property bool done: win.justCompleted || win.scanPhase > modelData.step
                                        property bool active: doctor.busy && win.scanPhase === modelData.step
                                        width: (parent.width - 30) / 4
                                        height: 44
                                        radius: 8
                                        color: done ? Qt.rgba(52/255, 211/255, 153/255, 0.08) : (active ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.015))
                                        border.width: 1
                                        border.color: done ? Qt.rgba(52/255, 211/255, 153/255, 0.45) : (active ? Qt.rgba(1, 1, 1, 0.22) : win.borderSubtle)
                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 8
                                            Rectangle {
                                                width: 7; height: 7; radius: 3.5
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: done ? win.emerald : (active ? win.fgPearl : win.fgMuted)
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modelData.title
                                                color: done ? win.emerald : (active ? win.fgPearl : win.fgMuted)
                                                font.family: "Inter"; font.pixelSize: 11; font.weight: active || done ? Font.Medium : Font.Normal
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle { width: parent.width; height: 1; color: win.borderSubtle }

                            Column {
                                width: parent.width
                                spacing: 0

                                Text {
                                    visible: doctor.issues.length === 0
                                    text: "No se encontraron problemas ni cachés excesivas."
                                    color: win.emerald; font.family: "Inter"; font.pixelSize: 13
                                }

                                Repeater {
                                    model: doctor.issues
                                    delegate: Item {
                                        required property var modelData
                                        width: contentCol.width
                                        height: 58

                                        Row {
                                            anchors.fill: parent; spacing: 14
                                            Text { anchors.verticalCenter: parent.verticalCenter; width: 92; text: modelData.cat; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter; width: parent.width - 110; spacing: 2
                                                Text { text: modelData.title; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 13 }
                                                Text { text: modelData.detail; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                                            }
                                        }
                                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.05) }
                                    }
                                }
                            }

                            // Tarjetas de resumen del sistema (evita pantalla vacía)
                            Grid {
                                width: parent.width
                                columns: 2
                                columnSpacing: 14
                                rowSpacing: 14

                                Repeater {
                                    model: [
                                        { title: "Espacio Recuperable", val: doctor.totalJunkStr, sub: "Cachés y temporales listos para limpiar", tab: "storage" },
                                        { title: "Memoria RAM", val: doctor.ramPct + "% en uso", sub: doctor.ramAvailGb + " disponibles ahora", tab: "speed" },
                                        { title: "Escudo de Seguridad", val: doctor.threats.length === 0 ? "Protegido" : (doctor.threats.length + " alertas"), sub: doctor.clamavStatus, tab: "antivirus" },
                                        { title: "Archivos Duplicados", val: doctor.duplicates.length + " grupos", sub: "Fotos, videos y archivos idénticos", tab: "duplicates" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: (contentCol.width - 14) / 2
                                        height: 92
                                        radius: 14
                                        color: Qt.rgba(1, 1, 1, 0.025)
                                        border.width: 1
                                        border.color: sumHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : win.borderSubtle

                                        Column {
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 4
                                            Text { text: modelData.title; color: win.fgMuted; font.family: "Inter"; font.pixelSize: 11 }
                                            Text { text: modelData.val; color: win.fgPearl; font.family: "JetBrains Mono"; font.pixelSize: 18; font.weight: Font.Medium }
                                            Text { text: modelData.sub; color: "#a1a1aa"; font.family: "Inter"; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                                        }
                                        HoverHandler { id: sumHov }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.currentTab = modelData.tab }
                                    }
                                }
                            }
                        }

                        // 2. TAB SEGURIDAD
                        Column {
                            visible: win.currentTab === "antivirus"
                            width: parent.width
                            spacing: 20

                            Row {
                                width: parent.width
                                spacing: 18

                                // Escudo + Lupa animada buscando amenazas
                                Canvas {
                                    id: secRadarCanvas
                                    width: 76; height: 76
                                    anchors.verticalCenter: parent.verticalCenter
                                    property real scanPhaseAng: 0.0
                                    NumberAnimation on scanPhaseAng {
                                        running: doctor.busy && win.currentTab === "antivirus"
                                        from: 0; to: Math.PI * 2; duration: 1500; loops: Animation.Infinite
                                    }
                                    onScanPhaseAngChanged: requestPaint()
                                    Connections {
                                        target: doctor
                                        function onBusyChanged() { secRadarCanvas.requestPaint() }
                                    }
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const cx = width / 2;
                                        const cy = height / 2;

                                        // Subtle pulse ring during scan
                                        if (doctor.busy) {
                                            const p = (Math.sin(scanPhaseAng * 2) + 1) * 0.5;
                                            ctx.strokeStyle = Qt.rgba(0.204, 0.827, 0.60, 0.2 + p * 0.35);
                                            ctx.lineWidth = 1.5;
                                            ctx.beginPath();
                                            ctx.arc(cx, cy, 32 + p * 4, 0, Math.PI * 2);
                                            ctx.stroke();
                                        }

                                        // Vector Shield
                                        ctx.strokeStyle = doctor.threats.length === 0 ? "#34d399" : "#f43f5e";
                                        ctx.lineWidth = 2.0;
                                        ctx.lineCap = "round";
                                        ctx.lineJoin = "round";
                                        ctx.beginPath();
                                        ctx.moveTo(cx, 13);
                                        ctx.lineTo(cx + 21, 22);
                                        ctx.lineTo(cx + 21, 39);
                                        ctx.quadraticCurveTo(cx + 21, 55, cx, 63);
                                        ctx.quadraticCurveTo(cx - 21, 55, cx - 21, 39);
                                        ctx.lineTo(cx - 21, 22);
                                        ctx.closePath();
                                        ctx.stroke();

                                        // Animated Magnifying Glass (Lupa) orbiting when scanning, or Checkmark when clean
                                        if (doctor.busy) {
                                            const lx = cx + Math.cos(scanPhaseAng) * 11;
                                            const ly = cy + Math.sin(scanPhaseAng * 1.5) * 8;
                                            ctx.strokeStyle = "#f4f4f5";
                                            ctx.lineWidth = 2.0;
                                            ctx.beginPath();
                                            ctx.arc(lx, ly, 8.5, 0, Math.PI * 2);
                                            ctx.stroke();
                                            ctx.beginPath();
                                            ctx.moveTo(lx + 6, ly + 6);
                                            ctx.lineTo(lx + 13, ly + 13);
                                            ctx.stroke();
                                        } else if (doctor.threats.length === 0) {
                                            ctx.strokeStyle = "#34d399";
                                            ctx.lineWidth = 2.0;
                                            ctx.beginPath();
                                            ctx.moveTo(cx - 8, cy + 1);
                                            ctx.lineTo(cx - 2, cy + 7);
                                            ctx.lineTo(cx + 10, cy - 6);
                                            ctx.stroke();
                                        }
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 256; spacing: 4
                                    Text { text: "Escudo y Seguridad"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 18; font.weight: Font.Medium }
                                    Text {
                                        text: doctor.busy ? doctor.statusText : "Análisis heurístico de scripts ocultos, servicios y ClamAV"
                                        color: doctor.busy ? win.emerald : win.fgMuted; font.family: "Inter"; font.pixelSize: 12
                                    }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 150; height: 34; radius: 17; color: win.fgPearl
                                    Text { anchors.centerIn: parent; text: doctor.busy ? "Buscando..." : "Escanear Ahora"; color: "#09090b"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !doctor.busy; onClicked: doctor.runSecurityScan() }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: win.borderSubtle }

                            // Lista detallada de áreas auditadas en Seguridad
                            Repeater {
                                model: doctor.securityChecks
                                delegate: Item {
                                    required property var modelData
                                    width: contentCol.width; height: 52
                                    Row {
                                        anchors.fill: parent; spacing: 14
                                        StrokeIcon { anchors.verticalCenter: parent.verticalCenter; kind: "shield"; strokeCol: modelData.ok ? win.emerald : "#f43f5e" }
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter; width: parent.width - 140; spacing: 2
                                            Text { text: modelData.area; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 13 }
                                            Text { text: modelData.detail; color: win.fgMuted; font.family: "Inter"; font.pixelSize: 11 }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: doctor.busy ? "Escaneando..." : (modelData.ok ? "Limpio" : "Alerta")
                                            color: doctor.busy ? win.fgMuted : (modelData.ok ? win.emerald : "#f43f5e")
                                            font.family: "JetBrains Mono"; font.pixelSize: 11
                                        }
                                    }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.05) }
                                }
                            }

                            Text {
                                visible: doctor.threats.length === 0 && !doctor.busy
                                text: "Sistema limpio: sin amenazas o scripts sospechosos detectados."
                                color: win.emerald; font.family: "Inter"; font.pixelSize: 13
                            }

                            Repeater {
                                model: doctor.threats
                                delegate: Item {
                                    required property var modelData
                                    width: contentCol.width; height: 60
                                    Row {
                                        anchors.fill: parent; spacing: 14
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter; width: parent.width - 110; spacing: 2
                                            Text { text: modelData.name; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 13 }
                                            Text { text: modelData.path; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                                        }
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter; width: 90; height: 28; radius: 14
                                            color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: win.borderSubtle
                                            Text { anchors.centerIn: parent; text: "Eliminar"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 11 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.removeThreat(modelData.path) }
                                        }
                                    }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.05) }
                                }
                            }
                        }

                        // 3. TAB ALMACENAMIENTO
                        Column {
                            visible: win.currentTab === "storage"
                            width: parent.width
                            spacing: 20

                            Column {
                                width: parent.width; spacing: 8
                                Row {
                                    width: parent.width; spacing: 12
                                    Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 230; text: "Almacenamiento NVMe"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 18; font.weight: Font.Medium }
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: doctor.diskPct + "% usado"; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 112; height: 30; radius: 15; color: win.fgPearl
                                        Text { anchors.centerIn: parent; text: doctor.busy ? "Limpiando..." : "Limpiar Todo"; color: "#09090b"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Medium }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !doctor.busy; onClicked: doctor.cleanAllJunk() }
                                    }
                                }
                                Rectangle {
                                    width: parent.width; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.07); clip: true
                                    Rectangle {
                                        width: parent.width * Math.min(1.0, doctor.diskPct / 100.0); height: 5; radius: 2.5; color: win.fgPearl
                                        Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                                    }
                                    // Sweep de limpieza animada
                                    Rectangle {
                                        visible: doctor.busy
                                        width: 140; height: 5; radius: 2.5; color: win.emerald
                                        SequentialAnimation on x {
                                            running: doctor.busy && win.currentTab === "storage"
                                            loops: Animation.Infinite
                                            NumberAnimation { from: -140; to: 800; duration: 900; easing.type: Easing.InOutQuad }
                                        }
                                    }
                                }
                            }
                            // Estado animado de limpieza / finalización en Almacenamiento
                            Rectangle {
                                visible: doctor.busy || win.justCompleted
                                width: parent.width; height: 42; radius: 10
                                color: win.justCompleted ? Qt.rgba(52/255, 211/255, 153/255, 0.1) : Qt.rgba(1, 1, 1, 0.03)
                                border.width: 1; border.color: win.justCompleted ? Qt.rgba(52/255, 211/255, 153/255, 0.45) : win.borderSubtle
                                Row {
                                    anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                    Canvas {
                                        id: cleanSpin
                                        width: 16; height: 16; anchors.verticalCenter: parent.verticalCenter
                                        property real ang: 0
                                        NumberAnimation on ang { running: doctor.busy && win.currentTab === "storage"; from: 0; to: Math.PI * 2; duration: 850; loops: Animation.Infinite }
                                        onAngChanged: requestPaint()
                                        onPaint: {
                                            const ctx = getContext("2d"); ctx.clearRect(0,0,16,16);
                                            ctx.strokeStyle = "#34d399"; ctx.lineWidth = 1.8; ctx.lineCap = "round";
                                            ctx.beginPath();
                                            if (doctor.busy) ctx.arc(8, 8, 6, ang, ang + Math.PI * 1.2);
                                            else { ctx.moveTo(3, 8.5); ctx.lineTo(6.5, 12); ctx.lineTo(13, 4.5); }
                                            ctx.stroke();
                                        }
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: doctor.busy ? doctor.statusText : (doctor.lastResult.length > 0 ? doctor.lastResult : "Limpieza de almacenamiento finalizada")
                                        color: win.justCompleted ? win.emerald : win.fgPearl; font.family: "Inter"; font.pixelSize: 12
                                    }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: win.borderSubtle }

                            Repeater {
                                model: doctor.junkItems
                                delegate: Item {
                                    required property var modelData
                                    width: contentCol.width; height: 58
                                    Row {
                                        anchors.fill: parent; spacing: 14
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter; width: parent.width - 190; spacing: 2
                                            Text { text: modelData.name; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 13 }
                                            Text { text: modelData.path; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                        }
                                        Text { anchors.verticalCenter: parent.verticalCenter; width: 80; text: modelData.sizeStr; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 12; horizontalAlignment: Text.AlignRight }
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter; width: 84; height: 28; radius: 14
                                            color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: win.borderSubtle
                                            Text { anchors.centerIn: parent; text: "Limpiar"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 11 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.cleanJunkItem(modelData.id) }
                                        }
                                    }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.05) }
                                }
                            }
                        }

                        // 4. TAB APPS INACTIVAS
                        Column {
                            visible: win.currentTab === "unused"
                            width: parent.width
                            spacing: 18

                            Text { text: "Aplicaciones Inactivas (por último acceso)"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 18; font.weight: Font.Medium }
                            Rectangle { width: parent.width; height: 1; color: win.borderSubtle }

                            Repeater {
                                model: doctor.unusedApps
                                delegate: Item {
                                    required property var modelData
                                    width: contentCol.width; height: 56
                                    Row {
                                        anchors.fill: parent; spacing: 14
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; radius: 8
                                            color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: win.borderSubtle
                                            Image {
                                                visible: (modelData.iconPath || "").length > 0
                                                anchors.centerIn: parent; width: 24; height: 24
                                                source: modelData.iconPath || ""
                                                sourceSize: Qt.size(48, 48)
                                                asynchronous: true
                                            }
                                            Text {
                                                visible: (modelData.iconPath || "").length === 0
                                                anchors.centerIn: parent; text: modelData.tag; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 10
                                            }
                                        }
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter; width: parent.width - 230
                                            Text { text: modelData.name; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 13 }
                                            Text { text: "Último uso: " + modelData.lastUsed + "  •  " + modelData.size; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                        }
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter; width: 102; height: 28; radius: 14
                                            color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: win.borderSubtle
                                            Text { anchors.centerIn: parent; text: "Desinstalar"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 11 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.uninstallApp(modelData.pkg) }
                                        }
                                    }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.05) }
                                }
                            }
                        }

                        // 5. TAB DUPLICADOS SHA-256
                        Column {
                            visible: win.currentTab === "duplicates"
                            width: parent.width
                            spacing: 18

                            Row {
                                width: parent.width
                                Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 178; text: "Archivos, Fotos y Videos Duplicados"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 17; font.weight: Font.Medium }
                                Rectangle {
                                    visible: doctor.duplicates.length > 0
                                    width: 172; height: 32; radius: 16; color: win.fgPearl
                                    Text { anchors.centerIn: parent; text: "Limpiar Todas las Copias"; color: "#09090b"; font.family: "Inter"; font.pixelSize: 11; font.weight: Font.Medium }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.deleteAllDuplicates() }
                                }
                            }

                            // Filtros de duplicados: Todos | Fotos | Videos | Archivos
                            Row {
                                spacing: 8
                                Repeater {
                                    model: [
                                        { id: "all", label: "Todos" },
                                        { id: "IMG", label: "Fotos" },
                                        { id: "VID", label: "Videos" },
                                        { id: "ARC", label: "Archivos" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool act: win.dupFilter === modelData.id
                                        width: dfLbl.implicitWidth + 24; height: 28; radius: 14
                                        color: act ? win.fgPearl : Qt.rgba(1, 1, 1, 0.05)
                                        border.width: 1; border.color: act ? win.fgPearl : win.borderSubtle
                                        Text { id: dfLbl; anchors.centerIn: parent; text: modelData.label; color: act ? "#09090b" : "#a1a1aa"; font.family: "Inter"; font.pixelSize: 11; font.weight: act ? Font.Medium : Font.Normal }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.dupFilter = modelData.id }
                                    }
                                }
                            }
                            Rectangle { width: parent.width; height: 1; color: win.borderSubtle }

                            Text {
                                visible: doctor.duplicates.length === 0
                                text: "No se encontraron archivos, fotos ni videos duplicados en tus carpetas personales."
                                color: win.emerald; font.family: "Inter"; font.pixelSize: 13
                            }

                            Repeater {
                                model: doctor.duplicates
                                delegate: Column {
                                    required property var modelData
                                    visible: win.dupFilter === "all" || modelData.mediaTag === win.dupFilter || (win.dupFilter === "ARC" && modelData.mediaTag !== "IMG" && modelData.mediaTag !== "VID")
                                    width: contentCol.width; spacing: 8
                                    Row {
                                        width: parent.width; spacing: 12
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 44; height: 44; radius: 8; clip: true
                                            color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: win.borderSubtle
                                            Image {
                                                visible: modelData.isImage
                                                anchors.fill: parent
                                                source: modelData.previewPath || ""
                                                sourceSize: Qt.size(96, 96)
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                            }
                                            Text {
                                                visible: !modelData.isImage
                                                anchors.centerIn: parent
                                                text: modelData.mediaTag || "ARC"
                                                color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 10
                                            }
                                        }
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; spacing: 2
                                            Text { text: modelData.name; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 13; font.weight: Font.Medium; elide: Text.ElideRight; width: parent.width }
                                            Text { text: modelData.sizeEach + "  •  " + modelData.hash; color: win.fgMuted; font.family: "Inter"; font.pixelSize: 11 }
                                        }
                                    }
                                    Repeater {
                                        model: modelData.files
                                        delegate: Item {
                                            required property var modelData
                                            width: contentCol.width; height: 38
                                            Row {
                                                anchors.fill: parent; spacing: 10
                                                Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 178; text: modelData.shortPath || modelData.path; color: "#a1a1aa"; font.family: "Inter"; font.pixelSize: 11; elide: Text.ElideMiddle }
                                                Rectangle {
                                                    anchors.verticalCenter: parent.verticalCenter; width: 54; height: 24; radius: 12
                                                    color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: win.borderSubtle
                                                    Text { anchors.centerIn: parent; text: "Ver"; color: "#a1a1aa"; font.family: "Inter"; font.pixelSize: 10 }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.openPath(modelData.path) }
                                                }
                                                Text { visible: modelData.keep; anchors.verticalCenter: parent.verticalCenter; width: 76; horizontalAlignment: Text.AlignCenter; text: "ORIGINAL"; color: win.emerald; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                                Rectangle {
                                                    visible: !modelData.keep
                                                    anchors.verticalCenter: parent.verticalCenter; width: 76; height: 24; radius: 12
                                                    color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: win.borderSubtle
                                                    Text { anchors.centerIn: parent; text: "Eliminar"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 10 }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.deleteDuplicate(modelData.path) }
                                                }
                                            }
                                        }
                                    }
                                    Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.05) }
                                }
                            }
                        }

                        // 6. TAB MEMORIA & INICIO
                        Column {
                            visible: win.currentTab === "speed"
                            width: parent.width
                            spacing: 20

                            Row {
                                width: parent.width
                                Column {
                                    width: parent.width - 150; spacing: 4
                                    Text { text: "Memoria RAM y Arranque"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 18; font.weight: Font.Medium }
                                    Text { text: "Uso: " + doctor.ramText + " (" + doctor.ramPct + "%)  •  Caché: " + doctor.ramCachedGb + "  •  Libre: " + doctor.ramAvailGb; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                                }
                                Rectangle {
                                    width: 138; height: 34; radius: 17; color: win.fgPearl
                                    Text { anchors.centerIn: parent; text: doctor.busy ? "Liberando..." : "Liberar RAM"; color: "#09090b"; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !doctor.busy; onClicked: doctor.freeRam() }
                                }
                            }

                            Rectangle {
                                width: parent.width; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.07); clip: true
                                Rectangle {
                                    width: parent.width * Math.min(1.0, doctor.ramPct / 100.0); height: 5; radius: 2.5; color: win.justCompleted ? win.emerald : win.fgPearl
                                    Behavior on width { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
                                }
                                Rectangle {
                                    visible: doctor.busy
                                    width: 140; height: 5; radius: 2.5; color: win.emerald
                                    SequentialAnimation on x {
                                        running: doctor.busy && win.currentTab === "speed"
                                        loops: Animation.Infinite
                                        NumberAnimation { from: -140; to: 800; duration: 850; easing.type: Easing.InOutQuad }
                                    }
                                }
                            }

                            // Animación de finalización en Memoria RAM
                            Rectangle {
                                visible: doctor.busy || win.justCompleted
                                width: parent.width; height: 44; radius: 10
                                color: win.justCompleted ? Qt.rgba(52/255, 211/255, 153/255, 0.1) : Qt.rgba(1, 1, 1, 0.03)
                                border.width: 1; border.color: win.justCompleted ? Qt.rgba(52/255, 211/255, 153/255, 0.45) : win.borderSubtle
                                Row {
                                    anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                    Canvas {
                                        id: ramDoneCanvas
                                        width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter
                                        property real ang: 0
                                        NumberAnimation on ang { running: doctor.busy && win.currentTab === "speed"; from: 0; to: Math.PI * 2; duration: 800; loops: Animation.Infinite }
                                        onAngChanged: requestPaint()
                                        onPaint: {
                                            const ctx = getContext("2d"); ctx.clearRect(0,0,18,18);
                                            ctx.strokeStyle = "#34d399"; ctx.lineWidth = 1.8; ctx.lineCap = "round"; ctx.lineJoin = "round";
                                            ctx.beginPath();
                                            if (doctor.busy) {
                                                ctx.arc(9, 9, 6.5, ang, ang + Math.PI * 1.25);
                                            } else {
                                                ctx.arc(9, 9, 7, 0, Math.PI * 2);
                                                ctx.moveTo(5.5, 9.2); ctx.lineTo(8, 11.7); ctx.lineTo(12.8, 6.5);
                                            }
                                            ctx.stroke();
                                        }
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: doctor.busy ? doctor.statusText : (doctor.lastResult.length > 0 ? doctor.lastResult : "Memoria RAM liberada y optimizada")
                                        color: win.justCompleted ? win.emerald : win.fgPearl; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium
                                    }
                                }
                            }

                            Rectangle { width: parent.width; height: 1; color: win.borderSubtle }

                            Text { text: "Procesos con mayor uso de RAM"; color: win.fgMuted; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }

                            Repeater {
                                model: doctor.topMemProcs
                                delegate: Item {
                                    required property var modelData
                                    width: contentCol.width; height: 42
                                    Row {
                                        anchors.fill: parent; spacing: 12
                                        Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 210; text: modelData.name; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 12; elide: Text.ElideRight }
                                        Text { anchors.verticalCenter: parent.verticalCenter; width: 96; text: modelData.memStr + " (" + modelData.pct + ")"; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11; horizontalAlignment: Text.AlignRight }
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter; width: 84; height: 24; radius: 12
                                            color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: win.borderSubtle
                                            Text { anchors.centerIn: parent; text: "Finalizar"; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 10 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.killMemProc(modelData.pid, modelData.name) }
                                        }
                                    }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.04) }
                                }
                            }

                            Rectangle { width: parent.width; height: 1; color: win.borderSubtle }

                            Text { text: "Aplicaciones y servicios al inicio"; color: win.fgMuted; font.family: "Inter"; font.pixelSize: 12; font.weight: Font.Medium }

                            Repeater {
                                model: doctor.autostartItems
                                delegate: Item {
                                    required property var modelData
                                    width: contentCol.width; height: 52
                                    Row {
                                        anchors.fill: parent; spacing: 14
                                        Column {
                                            anchors.verticalCenter: parent.verticalCenter; width: parent.width - 110
                                            Text { text: modelData.name; color: win.fgPearl; font.family: "Inter"; font.pixelSize: 13 }
                                            Text { text: modelData.detail; color: win.fgMuted; font.family: "JetBrains Mono"; font.pixelSize: 10; elide: Text.ElideRight; width: parent.width }
                                        }
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter; width: 88; height: 26; radius: 13
                                            color: modelData.enabled ? Qt.rgba(52/255, 211/255, 153/255, 0.14) : Qt.rgba(1, 1, 1, 0.05)
                                            border.width: 1; border.color: modelData.enabled ? win.emerald : win.borderSubtle
                                            Text { anchors.centerIn: parent; text: modelData.enabled ? "Activo" : "Inactivo"; color: modelData.enabled ? win.emerald : win.fgMuted; font.family: "Inter"; font.pixelSize: 11 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: doctor.toggleAutostart(modelData.id, modelData.kind, !modelData.enabled) }
                                        }
                                    }
                                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.05) }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Toast flotante minimalista
        Rectangle {
            visible: win.toastText.length > 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 20
            anchors.horizontalCenter: parent.horizontalCenter
            width: tstTxt.implicitWidth + 32
            height: 34
            radius: 17
            color: Qt.rgba(24 / 255, 24 / 255, 27 / 255, 0.95)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)

            Text {
                id: tstTxt
                anchors.centerIn: parent
                text: win.toastText
                color: "#e4e4e7"
                font.family: "Inter"
                font.pixelSize: 12
            }
        }
    }
}

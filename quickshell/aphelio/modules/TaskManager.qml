import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

FloatingWindow {
    id: tmWin

    visible: Theme.taskMgrOpen
    title: "Administrador de Tareas — Aphelio OS"
    implicitWidth: 880
    implicitHeight: 580
    minimumSize: Qt.size(680, 440)
    color: "transparent"

    property string activeTab: "processes" // processes | performance | windows
    property string searchQuery: ""
    property string sortBy: "cpu"          // cpu | mem
    property int selectedPid: -1
    property string selectedComm: ""
    property var procList: []
    property var cpuHistory: [8, 12, 10, 15, 11, 14, 9, 13, 12, 10, 14, 16, 12, 11, 13, 15, 12, 10, 14, 12]
    property var ramHistory: [24, 24, 25, 25, 25, 26, 25, 25, 26, 26, 26, 26, 27, 26, 26, 26, 26, 26, 26, 26]

    Process {
        id: procPoll
        command: ["bash", "-c", "ps -eo pid=,comm=,%cpu=,%mem=,rss= --sort=-%" + tmWin.sortBy + " | head -n 45"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                const out = [];
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (!l) continue;
                    const p = l.split(/\s+/);
                    if (p.length >= 5) {
                        const pid = parseInt(p[0], 10);
                        const rssKb = parseInt(p[p.length - 1], 10) || 0;
                        const memPct = p[p.length - 2];
                        const cpuPct = p[p.length - 3];
                        const comm = p.slice(1, p.length - 3).join(" ");
                        out.push({
                            pid: pid,
                            comm: comm,
                            cpu: parseFloat(cpuPct) || 0,
                            mem: parseFloat(memPct) || 0,
                            ramMb: Math.round(rssKb / 1024)
                        });
                    }
                }
                tmWin.procList = out;
                const cHist = tmWin.cpuHistory.slice(1);
                cHist.push(Math.max(2, Math.min(100, Theme.cpuPct || 10)));
                tmWin.cpuHistory = cHist;
                const rVal = parseInt(String(Theme.ramPct || "25").replace(/[^0-9]/g, ""), 10) || 25;
                const rHist = tmWin.ramHistory.slice(1);
                rHist.push(Math.max(2, Math.min(100, rVal)));
                tmWin.ramHistory = rHist;
                if (cpuGraphCanvas.visible) cpuGraphCanvas.requestPaint();
                if (ramGraphCanvas.visible) ramGraphCanvas.requestPaint();
            }
        }
    }

    Timer {
        interval: 1500
        running: tmWin.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!procPoll.running) procPoll.running = true
    }

    readonly property var filteredProcs: {
        const q = searchQuery.trim().toLowerCase();
        if (!q) return procList;
        const out = [];
        for (let i = 0; i < procList.length; i++) {
            const it = procList[i];
            if (it.comm.toLowerCase().indexOf(q) !== -1 || String(it.pid).indexOf(q) !== -1) {
                out.push(it);
            }
        }
        return out;
    }

    function killSelected(force) {
        if (selectedPid <= 1) return;
        const sig = force ? "-9" : "-15";
        Quickshell.execDetached(["kill", sig, String(selectedPid)]);
        Theme.notify("Administrador de Tareas", "Proceso finalizado", selectedComm + " (PID " + selectedPid + ")");
        selectedPid = -1;
        selectedComm = "";
        if (!procPoll.running) procPoll.running = true;
    }

    Rectangle {
        id: tmPanel
        anchors.fill: parent
        radius: Theme.layoutProfile === "windows" ? 14 : Theme.menuRadius
        color: Theme.layoutProfile === "windows"
            ? Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.03), Math.min(1, Theme.surfaceBase.g + 0.03), Math.min(1, Theme.surfaceBase.b + 0.04), 0.99)
            : "transparent"
        border.width: 1
        border.color: Theme.borderSubtle
        focus: true
        Keys.onEscapePressed: Theme.taskMgrOpen = false

        FrostedGlass {
            visible: Theme.layoutProfile !== "windows"
            anchors.fill: parent
            panelX: 0
            panelY: 0
            screenW: tmWin.width
            screenH: tmWin.height
            cornerRadius: tmPanel.radius
        }

        Column {
            anchors.fill: parent
            spacing: 0

            // Barra de título arrastrable + Minimizar / Maximizar / Cerrar
            Item {
                width: parent.width
                height: 46

                DragHandler {
                    onActiveChanged: if (active) tmWin.startSystemMove()
                }

                Row {
                    anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                    Rectangle {
                        width: 10; height: 10; radius: 5; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Administrador de Tareas"
                        color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 20; width: tmBadge.implicitWidth + 14; radius: 10
                        color: Theme.accentSoft; border.width: 1; border.color: Theme.borderSubtle
                        Text { id: tmBadge; anchors.centerIn: parent; text: "CPU " + Theme.cpuPct + "% · RAM " + Theme.ramUsed; color: Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 10 }
                    }
                }

                Row {
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Rectangle {
                        width: 28; height: 28; radius: 14
                        color: tmMinH.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        HoverHandler { id: tmMinH }
                        Text { anchors.centerIn: parent; text: "󰖰"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tmWin.minimized = true }
                    }
                    Rectangle {
                        width: 28; height: 28; radius: 14
                        color: tmMaxH.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        HoverHandler { id: tmMaxH }
                        Text { anchors.centerIn: parent; text: tmWin.maximized ? "󰖯" : "󰖲"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tmWin.maximized = !tmWin.maximized }
                    }
                    Rectangle {
                        width: 28; height: 28; radius: 14
                        color: tmClsH.hovered ? Qt.rgba(244/255, 63/255, 94/255, 0.35) : Qt.rgba(1, 1, 1, 0.10)
                        HoverHandler { id: tmClsH }
                        Text { anchors.centerIn: parent; text: "󰅖"; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Theme.taskMgrOpen = false }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.borderSubtle }

            // Pestañas + Buscador + Finalizar tarea
            Item {
                width: parent.width
                height: 52

                Row {
                    anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Repeater {
                        model: [
                            { id: "processes",   label: "󰍛  Procesos" },
                            { id: "performance", label: "󰄪  Rendimiento" },
                            { id: "windows",     label: "󰖲  Ventanas (" + ToplevelManager.toplevels.values.length + ")" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool act: tmWin.activeTab === modelData.id
                            height: 32; width: tLbl.implicitWidth + 22; radius: 10
                            color: act ? Theme.accent : Theme.cardBg
                            border.width: 1; border.color: act ? "transparent" : Theme.borderSubtle
                            Text { id: tLbl; anchors.centerIn: parent; text: modelData.label; color: act ? "#090d16" : Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tmWin.activeTab = modelData.id }
                        }
                    }
                }

                Row {
                    visible: tmWin.activeTab === "processes"
                    anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8

                    Rectangle {
                        width: 200; height: 32; radius: 10; color: Theme.cardBg; border.width: 1; border.color: tmSearch.activeFocus ? Theme.accent : Theme.borderSubtle
                        TextInput {
                            id: tmSearch
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; clip: true
                            onTextChanged: tmWin.searchQuery = text
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Buscar proceso o PID..."; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 11; visible: parent.text.length === 0 }
                        }
                    }

                    Rectangle {
                        height: 32; width: endBtnLbl.implicitWidth + 20; radius: 10
                        color: tmWin.selectedPid > 1 ? "#f43f5e" : Theme.cardBg
                        border.width: 1; border.color: tmWin.selectedPid > 1 ? "transparent" : Theme.borderSubtle
                        opacity: tmWin.selectedPid > 1 ? 1.0 : 0.45
                        Text { id: endBtnLbl; anchors.centerIn: parent; text: "Finalizar tarea"; color: tmWin.selectedPid > 1 ? "#ffffff" : Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: true }
                        MouseArea {
                            anchors.fill: parent; enabled: tmWin.selectedPid > 1; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: tmWin.killSelected(false)
                        }
                    }
                }
            }

            // Contenido principal
            Item {
                width: parent.width
                height: parent.height - 99

                // 1. TAB PROCESOS
                Column {
                    visible: tmWin.activeTab === "processes"
                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; anchors.bottomMargin: 16
                    spacing: 0

                    Rectangle {
                        width: parent.width; height: 30; radius: 8; color: Qt.rgba(1, 1, 1, 0.05)
                        Row {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            Text { width: parent.width * 0.44; anchors.verticalCenter: parent.verticalCenter; text: "NOMBRE DEL PROCESO"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                            Text { width: parent.width * 0.16; anchors.verticalCenter: parent.verticalCenter; text: "PID"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                            Text {
                                width: parent.width * 0.20; anchors.verticalCenter: parent.verticalCenter
                                text: "CPU %" + (tmWin.sortBy === "cpu" ? " ▼" : ""); color: tmWin.sortBy === "cpu" ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { tmWin.sortBy = "cpu"; procPoll.running = true; } }
                            }
                            Text {
                                width: parent.width * 0.20; anchors.verticalCenter: parent.verticalCenter
                                text: "MEMORIA" + (tmWin.sortBy === "mem" ? " ▼" : ""); color: tmWin.sortBy === "mem" ? Theme.accent : Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { tmWin.sortBy = "mem"; procPoll.running = true; } }
                            }
                        }
                    }

                    ListView {
                        width: parent.width
                        height: parent.height - 34
                        clip: true
                        model: tmWin.filteredProcs
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isSel: tmWin.selectedPid === modelData.pid
                            width: ListView.view.width
                            height: 34
                            radius: 8
                            color: isSel ? Theme.accentSoft : (pRowH.hovered ? Qt.rgba(1, 1, 1, 0.04) : "transparent")
                            border.width: isSel ? 1 : 0
                            border.color: Theme.accent
                            HoverHandler { id: pRowH }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: { tmWin.selectedPid = modelData.pid; tmWin.selectedComm = modelData.comm; }
                            }
                            Row {
                                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                Text { width: parent.width * 0.44; anchors.verticalCenter: parent.verticalCenter; text: modelData.comm; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 11; font.bold: isSel; elide: Text.ElideRight }
                                Text { width: parent.width * 0.16; anchors.verticalCenter: parent.verticalCenter; text: String(modelData.pid); color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10 }
                                Text { width: parent.width * 0.20; anchors.verticalCenter: parent.verticalCenter; text: modelData.cpu.toFixed(1) + "%"; color: modelData.cpu > 25 ? "#fb7185" : Theme.accentLight; font.family: Theme.fontMono; font.pixelSize: 11; font.bold: true }
                                Text { width: parent.width * 0.20; anchors.verticalCenter: parent.verticalCenter; text: modelData.ramMb + " MB (" + modelData.mem.toFixed(1) + "%)"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: 10 }
                            }
                        }
                    }
                }

                // 2. TAB RENDIMIENTO
                Grid {
                    visible: tmWin.activeTab === "performance"
                    anchors.fill: parent; anchors.margins: 16
                    columns: 2; columnSpacing: 14; rowSpacing: 14

                    // Gráfica CPU
                    Rectangle {
                        width: (parent.width - 14) / 2
                        height: parent.height - 96
                        radius: 16; color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                        Column {
                            anchors.fill: parent; anchors.margins: 14; spacing: 8
                            Item {
                                width: parent.width; height: 24
                                Text { anchors.left: parent.left; text: "CPU"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 14; font.bold: true }
                                Text { anchors.right: parent.right; text: Theme.cpuPct + "%"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 15; font.bold: true }
                            }
                            Canvas {
                                id: cpuGraphCanvas
                                width: parent.width; height: parent.height - 34
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    const arr = tmWin.cpuHistory;
                                    if (!arr || arr.length < 2) return;
                                    ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.08);
                                    ctx.lineWidth = 1;
                                    for (let g = 1; g < 4; g++) {
                                        const gy = height * g / 4;
                                        ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke();
                                    }
                                    ctx.beginPath();
                                    for (let i = 0; i < arr.length; i++) {
                                        const px = i * width / (arr.length - 1);
                                        const py = height - (arr[i] / 100.0) * (height - 8) - 4;
                                        if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
                                    }
                                    ctx.strokeStyle = Theme.accent;
                                    ctx.lineWidth = 2.2;
                                    ctx.stroke();
                                    ctx.lineTo(width, height); ctx.lineTo(0, height); ctx.closePath();
                                    ctx.fillStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18);
                                    ctx.fill();
                                }
                            }
                        }
                    }

                    // Gráfica RAM
                    Rectangle {
                        width: (parent.width - 14) / 2
                        height: parent.height - 96
                        radius: 16; color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                        Column {
                            anchors.fill: parent; anchors.margins: 14; spacing: 8
                            Item {
                                width: parent.width; height: 24
                                Text { anchors.left: parent.left; text: "Memoria RAM"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 14; font.bold: true }
                                Text { anchors.right: parent.right; text: Theme.ramUsed; color: "#34d399"; font.family: Theme.fontMono; font.pixelSize: 14; font.bold: true }
                            }
                            Canvas {
                                id: ramGraphCanvas
                                width: parent.width; height: parent.height - 34
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    const arr = tmWin.ramHistory;
                                    if (!arr || arr.length < 2) return;
                                    ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.08);
                                    ctx.lineWidth = 1;
                                    for (let g = 1; g < 4; g++) {
                                        const gy = height * g / 4;
                                        ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke();
                                    }
                                    ctx.beginPath();
                                    for (let i = 0; i < arr.length; i++) {
                                        const px = i * width / (arr.length - 1);
                                        const py = height - (arr[i] / 100.0) * (height - 8) - 4;
                                        if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
                                    }
                                    ctx.strokeStyle = "#34d399";
                                    ctx.lineWidth = 2.2;
                                    ctx.stroke();
                                    ctx.lineTo(width, height); ctx.lineTo(0, height); ctx.closePath();
                                    ctx.fillStyle = "rgba(52, 211, 153, 0.18)";
                                    ctx.fill();
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: (parent.width - 14) / 2; height: 78; radius: 14; color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                        Column {
                            anchors.centerIn: parent; spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "GPU & Temperatura"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 11 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "GPU " + Theme.gpuPct + "%  ·  " + Theme.tempStr; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 13; font.bold: true }
                        }
                    }

                    Rectangle {
                        width: (parent.width - 14) / 2; height: 78; radius: 14; color: Theme.cardBg; border.width: 1; border.color: Theme.borderSubtle
                        Column {
                            anchors.centerIn: parent; spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Red y Energía"; color: Theme.textMuted; font.family: Theme.fontSans; font.pixelSize: 11 }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Theme.wifiSsid + "  ·  Bat " + Theme.batteryPct; color: Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 12; font.bold: true }
                        }
                    }
                }

                // 3. TAB VENTANAS ABIERTAS
                ListView {
                    visible: tmWin.activeTab === "windows"
                    anchors.fill: parent; anchors.margins: 16
                    clip: true; spacing: 8
                    model: ToplevelManager.toplevels.values
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width; height: 46; radius: 12
                        color: Theme.cardBg; border.width: 1; border.color: modelData.activated ? Theme.accent : Theme.borderSubtle
                        Row {
                            anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                            IconImage { anchors.verticalCenter: parent.verticalCenter; source: Quickshell.iconPath(modelData.appId || "", "application-x-executable"); implicitSize: 22; mipmap: true }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter; width: 440
                                Text { width: parent.width; text: modelData.title || modelData.appId || "Ventana"; color: Theme.textPrimary; font.family: Theme.fontSans; font.pixelSize: 12; font.bold: true; elide: Text.ElideRight }
                                Text { width: parent.width; text: modelData.appId || "wayland"; color: Theme.textMuted; font.family: Theme.fontMono; font.pixelSize: 10; elide: Text.ElideRight }
                            }
                        }
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                            Rectangle {
                                width: 72; height: 28; radius: 8; color: Theme.accent
                                Text { anchors.centerIn: parent; text: "Enfocar"; color: "#090d16"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { modelData.minimized = false; modelData.activate(); } }
                            }
                            Rectangle {
                                width: 64; height: 28; radius: 8; color: Qt.rgba(244/255, 63/255, 94/255, 0.25); border.width: 1; border.color: "#f43f5e"
                                Text { anchors.centerIn: parent; text: "Cerrar"; color: "#fda4af"; font.family: Theme.fontSans; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelData.close() }
                            }
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property var tel: backend.telemetry
    property color accentColor: "#38bdf8"
    property string vizMode: "Dial" // Dial | Graf | Radar | Placa
    property string activePowerDock: tel.powerProfile === "power-saver" ? "Silent" : (tel.powerProfile === "performance" ? "Turbo" : "Performance")

    property var cpuHistory: [12, 18, 15, 22, 19, 25, 21, 18, 24, 20, 16, 14]
    property var gpuHistory: [8, 12, 10, 16, 14, 20, 18, 15, 19, 14, 12, 10]
    property real animPhase: 0.0

    onTelChanged: {
        var ch = cpuHistory.slice(1);
        ch.push(tel.cpuPct || 0);
        cpuHistory = ch;
        var gh = gpuHistory.slice(1);
        gh.push(tel.gpuPct || 0);
        gpuHistory = gh;
    }

    Timer {
        interval: 16 // ~60fps
        running: root.visible
        repeat: true
        onTriggered: {
            root.animPhase += 0.04;
            heroCanvas.requestPaint();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 14

        // Main 3-Column Bento Grid (strictly 1:1:1 equal width)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            // COLUMN 1: Interchangeable Central Visualizer
            GlassCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "TELEMETRÍA CENTRAL"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                            Text { text: root.vizMode === "Dial" ? "Aro Térmico 60fps" : (root.vizMode === "Graf" ? "Osciloscopio en Vivo" : (root.vizMode === "Radar" ? "Radar Pentagonal" : "Esquemática BORE")); color: "#f4f4f5"; font.pixelSize: 14; font.weight: Font.DemiBold }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            height: 28
                            width: vizSegRow.width + 6
                            radius: 999
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            Row {
                                id: vizSegRow
                                anchors.centerIn: parent
                                spacing: 2
                                Repeater {
                                    model: ["Dial", "Graf", "Radar", "Placa"]
                                    Rectangle {
                                        height: 22
                                        width: lblViz.implicitWidth + 14
                                        radius: 999
                                        color: root.vizMode === modelData ? "#f7f2e6" : "transparent"
                                        Text {
                                            id: lblViz
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                            color: root.vizMode === modelData ? "#090a0d" : "#a1a1aa"
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.vizMode = modelData
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 60fps Canvas
                    Canvas {
                        id: heroCanvas
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        antialiasing: true

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();
                            var w = width, h = height;
                            var cx = w / 2, cy = h / 2;
                            var cpuP = tel.cpuPct || 0;
                            var gpuP = tel.gpuPct || 0;
                            var cpuT = tel.cpuTemp || 42;
                            var accent = root.accentColor.toString();

                            if (root.vizMode === "Dial") {
                                var r = Math.min(w, h) * 0.36;
                                // Outer glow ring
                                ctx.strokeStyle = "rgba(255,255,255,0.07)";
                                ctx.lineWidth = 10;
                                ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.stroke();

                                // Animated arc
                                var startA = -Math.PI * 0.5;
                                var endA = startA + (Math.max(4, cpuP) / 100.0) * Math.PI * 2;
                                var grad = ctx.createLinearGradient(cx - r, cy - r, cx + r, cy + r);
                                grad.addColorStop(0, accent);
                                grad.addColorStop(1, "#fb7185");
                                ctx.strokeStyle = grad;
                                ctx.lineWidth = 10;
                                ctx.lineCap = "round";
                                ctx.beginPath(); ctx.arc(cx, cy, r, startA, endA); ctx.stroke();

                                // Breathing pulse orbit
                                var pulseR = r + 14 + Math.sin(root.animPhase) * 3;
                                ctx.strokeStyle = "rgba(56, 189, 248, 0.22)";
                                ctx.lineWidth = 1.5;
                                ctx.beginPath(); ctx.arc(cx, cy, pulseR, root.animPhase * 0.4, root.animPhase * 0.4 + Math.PI * 1.3); ctx.stroke();

                                // Center text
                                ctx.fillStyle = "#f7f2e6";
                                ctx.font = "600 32px 'JetBrains Mono', monospace";
                                ctx.textAlign = "center";
                                ctx.fillText(cpuP + "%", cx, cy + 6);
                                ctx.fillStyle = "#a1a1aa";
                                ctx.font = "500 11px 'Inter', sans-serif";
                                ctx.fillText("CPU · " + (tel.cpuMhz || 0) + " MHz", cx, cy + 26);
                            } else if (root.vizMode === "Graf") {
                                var pad = 16;
                                var gw = w - pad * 2, gh = h - pad * 2;
                                ctx.strokeStyle = "rgba(255,255,255,0.06)";
                                ctx.lineWidth = 1;
                                for (var g = 0; g <= 4; g++) {
                                    var gy = pad + (gh / 4) * g;
                                    ctx.beginPath(); ctx.moveTo(pad, gy); ctx.lineTo(w - pad, gy); ctx.stroke();
                                }
                                function drawWave(arr, strokeC) {
                                    ctx.strokeStyle = strokeC;
                                    ctx.lineWidth = 2.4;
                                    ctx.beginPath();
                                    for (var i = 0; i < arr.length; i++) {
                                        var px = pad + (i / Math.max(1, arr.length - 1)) * gw;
                                        var py = pad + gh - (Math.min(100, arr[i]) / 100.0) * gh;
                                        if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
                                    }
                                    ctx.stroke();
                                }
                                drawWave(root.cpuHistory, accent);
                                drawWave(root.gpuHistory, "#fb7185");
                            } else if (root.vizMode === "Radar") {
                                var rad = Math.min(w, h) * 0.34;
                                var labels = ["CPU", "Enfriamiento", "Silencio", "Ahorro", "GPU"];
                                var vals = [
                                    Math.max(0.2, cpuP / 100.0),
                                    0.78,
                                    root.activePowerDock === "Silent" ? 0.92 : 0.45,
                                    root.activePowerDock === "Eco" ? 0.9 : 0.38,
                                    Math.max(0.25, gpuP / 100.0 + 0.15)
                                ];
                                ctx.strokeStyle = "rgba(255,255,255,0.09)";
                                ctx.lineWidth = 1;
                                for (var ring = 1; ring <= 3; ring++) {
                                    ctx.beginPath();
                                    for (var k = 0; k < 5; k++) {
                                        var a = -Math.PI / 2 + k * (Math.PI * 2 / 5);
                                        var rx = cx + Math.cos(a) * rad * (ring / 3);
                                        var ry = cy + Math.sin(a) * rad * (ring / 3);
                                        if (k === 0) ctx.moveTo(rx, ry); else ctx.lineTo(rx, ry);
                                    }
                                    ctx.closePath(); ctx.stroke();
                                }
                                ctx.fillStyle = "rgba(56, 189, 248, 0.22)";
                                ctx.strokeStyle = accent;
                                ctx.lineWidth = 2;
                                ctx.beginPath();
                                for (var k2 = 0; k2 < 5; k2++) {
                                    var a2 = -Math.PI / 2 + k2 * (Math.PI * 2 / 5);
                                    var vx = cx + Math.cos(a2) * rad * vals[k2];
                                    var vy = cy + Math.sin(a2) * rad * vals[k2];
                                    if (k2 === 0) ctx.moveTo(vx, vy); else ctx.lineTo(vx, vy);
                                }
                                ctx.closePath(); ctx.fill(); ctx.stroke();
                                ctx.fillStyle = "#a1a1aa";
                                ctx.font = "11px 'Inter', sans-serif";
                                ctx.textAlign = "center";
                                for (var k3 = 0; k3 < 5; k3++) {
                                    var a3 = -Math.PI / 2 + k3 * (Math.PI * 2 / 5);
                                    ctx.fillText(labels[k3], cx + Math.cos(a3) * (rad + 18), cy + Math.sin(a3) * (rad + 18) + 4);
                                }
                            } else {
                                // Placa schematic
                                ctx.strokeStyle = "rgba(56, 189, 248, 0.35)";
                                ctx.lineWidth = 1.5;
                                ctx.strokeRect(cx - 88, cy - 68, 176, 136);
                                ctx.strokeStyle = "#f7f2e6";
                                ctx.strokeRect(cx - 30, cy - 30, 60, 60);
                                ctx.fillStyle = "#f7f2e6";
                                ctx.font = "600 11px 'JetBrains Mono', monospace";
                                ctx.textAlign = "center";
                                ctx.fillText("BORE", cx, cy - 2);
                                ctx.fillStyle = accent;
                                ctx.fillText("1000Hz", cx, cy + 14);
                                ctx.fillStyle = "#34d399";
                                ctx.font = "10px 'JetBrains Mono', monospace";
                                ctx.fillText("ZRAM: " + (tel.zramUsedMb || 0) + "M", cx, cy + 54);
                            }
                        }
                    }

                    // Floating Thermal Capsule
                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 999
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            Text { text: "CPU " + (tel.cpuTemp || 0) + "°C"; color: "#38bdf8"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Text { text: "GPU " + (tel.gpuTemp || 0) + "°C"; color: "#fb7185"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Text { text: (tel.cpuWatts || 0) + " W"; color: "#f7f2e6"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        }
                    }
                }
            }

            // COLUMN 2: CPU + GPU + RAM Live Cards
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 12

                // CPU Card
                GlassCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "PROCESADOR"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: (tel.cpuPct || 0) + "%"; color: "#38bdf8"; font.family: "JetBrains Mono"; font.pixelSize: 16; font.bold: true }
                        }
                        Text { text: tel.cpuModel || "CPU x86_64"; color: "#f7f2e6"; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                        Rectangle {
                            Layout.fillWidth: true; height: 6; radius: 3; color: Qt.rgba(1,1,1,0.07)
                            Rectangle {
                                height: 6; radius: 3; color: "#38bdf8"
                                width: Math.max(4, parent.width * Math.min(1, (tel.cpuPct || 0) / 100.0))
                                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: (tel.cpuMhz || 0) + " MHz"; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Text { text: (tel.cpuTemp || 0) + "°C · " + (tel.cpuWatts || 0) + "W"; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        }
                    }
                }

                // GPU Card
                GlassCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "GRÁFICOS GPU"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: (tel.gpuPct || 0) + "%"; color: "#fb7185"; font.family: "JetBrains Mono"; font.pixelSize: 16; font.bold: true }
                        }
                        Text { text: tel.gpuName || "GPU Wayland"; color: "#f7f2e6"; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
                        Rectangle {
                            Layout.fillWidth: true; height: 6; radius: 3; color: Qt.rgba(1,1,1,0.07)
                            Rectangle {
                                height: 6; radius: 3; color: "#fb7185"
                                width: Math.max(4, parent.width * Math.min(1, (tel.gpuPct || 0) / 100.0))
                                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: (tel.gpuVramTotalMb > 0 ? (tel.gpuVramUsedMb + "/" + tel.gpuVramTotalMb + " MB") : "Wayland DRM"); color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Text { text: (tel.gpuTemp || 0) + "°C · " + (tel.gpuMhz || 0) + " MHz"; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                        }
                    }
                }

                // RAM & ZRAM Card
                GlassCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "MEMORIA & ZRAM"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: (tel.ramPct || 0) + "%"; color: "#34d399"; font.family: "JetBrains Mono"; font.pixelSize: 16; font.bold: true }
                        }
                        Text { text: (tel.ramUsedGb || 0) + " GB / " + (tel.ramTotalGb || 0) + " GB"; color: "#f7f2e6"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Rectangle {
                            Layout.fillWidth: true; height: 6; radius: 3; color: Qt.rgba(1,1,1,0.07)
                            Rectangle {
                                height: 6; radius: 3; color: "#34d399"
                                width: Math.max(4, parent.width * Math.min(1, (tel.ramPct || 0) / 100.0))
                                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            }
                        }
                        Text { text: "ZRAM zstd: " + (tel.zramUsedMb || 0) + " MB / " + (tel.zramTotalMb || 0) + " MB"; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 11 }
                    }
                }
            }

            // COLUMN 3: Dual Animated Turbines + System Controls + GPU MUX
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 12

                // Dual Turbines Card
                GlassCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 14

                        // CPU Turbine
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            VectorIcon {
                                name: "fan"
                                width: 34; height: 34
                                strokeColor: "#38bdf8"
                                RotationAnimation on rotation {
                                    from: 0; to: 360
                                    duration: backend.stressActive ? 350 : Math.max(450, 2600 - Math.min(2000, (tel.cpuFanRpm || 1200) / 2))
                                    loops: Animation.Infinite
                                    running: root.visible
                                }
                            }
                            ColumnLayout {
                                spacing: 2
                                Text { text: "TURBINA CPU"; color: "#71717a"; font.pixelSize: 10; font.bold: true }
                                Text { text: (tel.cpuFanRpm > 0 ? tel.cpuFanRpm : (backend.stressActive ? 4200 : 2100)) + " RPM"; color: "#f7f2e6"; font.family: "JetBrains Mono"; font.pixelSize: 13; font.bold: true }
                            }
                        }

                        // GPU Turbine
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            VectorIcon {
                                name: "fan"
                                width: 34; height: 34
                                strokeColor: "#fb7185"
                                RotationAnimation on rotation {
                                    from: 0; to: 360
                                    duration: backend.stressActive ? 320 : Math.max(500, 2800 - Math.min(2000, (tel.gpuFanRpm || 1000) / 2))
                                    loops: Animation.Infinite
                                    running: root.visible
                                }
                            }
                            ColumnLayout {
                                spacing: 2
                                Text { text: "TURBINA GPU"; color: "#71717a"; font.pixelSize: 10; font.bold: true }
                                Text { text: (tel.gpuFanRpm > 0 ? tel.gpuFanRpm : (backend.stressActive ? 3900 : 1850)) + " RPM"; color: "#f7f2e6"; font.family: "JetBrains Mono"; font.pixelSize: 13; font.bold: true }
                            }
                        }
                    }
                }

                // System & Kernel Toggles
                GlassCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 10
                        Text { text: "SISTEMA & KERNEL APHELIO"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 12
                            rowSpacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Bloqueo Super"; color: "#e4e4e7"; font.pixelSize: 11; Layout.fillWidth: true }
                                PillSwitch { checked: tel.superLocked || false; onToggled: (v) => backend.setSystemSwitch("superLocked", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Touchpad"; color: "#e4e4e7"; font.pixelSize: 11; Layout.fillWidth: true }
                                PillSwitch { checked: tel.touchpadEnabled !== false; onToggled: (v) => backend.setSystemSwitch("touchpadEnabled", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "PROTON_NTSYNC"; color: "#e4e4e7"; font.pixelSize: 11; Layout.fillWidth: true }
                                PillSwitch { checked: tel.ntsyncReady || false; accentColor: "#34d399"; onToggled: (v) => backend.setSystemSwitch("ntsyncReady", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "CAKE QoS"; color: "#e4e4e7"; font.pixelSize: 11; Layout.fillWidth: true }
                                PillSwitch { checked: tel.cakeQos !== false; accentColor: "#34d399"; onToggled: (v) => backend.setSystemSwitch("cakeQos", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Overdrive"; color: "#e4e4e7"; font.pixelSize: 11; Layout.fillWidth: true }
                                PillSwitch { checked: tel.overdriveEnabled || false; onToggled: (v) => backend.setSystemSwitch("overdriveEnabled", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "libmimalloc"; color: "#e4e4e7"; font.pixelSize: 11; Layout.fillWidth: true }
                                PillSwitch { checked: tel.mimallocReady || false; accentColor: "#34d399"; onToggled: (v) => backend.setSystemSwitch("mimallocReady", v) }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // GPU MUX Mode Selector
                        Text { text: "MODO GPU MUX"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: ["Ultimate", "Standard", "Eco", "Optimized"]
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 28
                                    radius: 999
                                    color: (tel.muxMode || "Standard") === modelData ? "#f7f2e6" : Qt.rgba(1,1,1,0.04)
                                    border.width: 1
                                    border.color: (tel.muxMode || "Standard") === modelData ? "#f7f2e6" : Qt.rgba(1,1,1,0.08)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: (tel.muxMode || "Standard") === modelData ? "#090a0d" : "#a1a1aa"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: backend.setMuxMode(modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom Floating Segmented Power Dock
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            height: 46
            width: dockRow.width + 16
            radius: 999
            color: "#0b0e17"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.1)

            Row {
                id: dockRow
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: ["Eco", "Silent", "Performance", "Turbo", "Manual"]
                    Rectangle {
                        height: 34
                        width: dockLbl.implicitWidth + 28
                        radius: 999
                        color: root.activePowerDock === modelData ? "#f7f2e6" : "transparent"
                        Behavior on color { ColorAnimation { duration: 180 } }

                        Text {
                            id: dockLbl
                            anchors.centerIn: parent
                            text: modelData
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: root.activePowerDock === modelData ? "#090a0d" : "#a1a1aa"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.activePowerDock = modelData;
                                backend.setPowerProfile(modelData);
                            }
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Item {
    id: root
    property string activePreset: "Standard"
    property var curvePoints: [
        { temp: 35, pct: 20 },
        { temp: 50, pct: 38 },
        { temp: 65, pct: 58 },
        { temp: 78, pct: 80 },
        { temp: 90, pct: 100 }
    ]
    property int dragIndex: -1

    property int cpuSpl: 45
    property int cpuSppt: 65
    property int gpuCoreOffset: 90
    property int gpuMemOffset: 200

    function loadPreset(name) {
        activePreset = name;
        if (name === "Silent") curvePoints = [{temp:35,pct:10},{temp:50,pct:22},{temp:65,pct:38},{temp:78,pct:58},{temp:90,pct:82}];
        else if (name === "Standard") curvePoints = [{temp:35,pct:20},{temp:50,pct:38},{temp:65,pct:58},{temp:78,pct:80},{temp:90,pct:100}];
        else if (name === "Turbo") curvePoints = [{temp:35,pct:35},{temp:50,pct:55},{temp:65,pct:75},{temp:78,pct:92},{temp:90,pct:100}];
        else curvePoints = [{temp:35,pct:85},{temp:50,pct:90},{temp:65,pct:95},{temp:78,pct:100},{temp:90,pct:100}];
        curveCanvas.requestPaint();
        backend.applyFanCurve(name, curvePoints);
    }

    RowLayout {
        anchors.fill: parent
        spacing: 14

        // LEFT: Interactive Draggable PWM Fan Curve
        GlassCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 520

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        spacing: 2
                        Text { text: "FAN XPERT PWM"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                        Text { text: "Curva Térmica Arrastrable (35°C – 90°C)"; color: "#f7f2e6"; font.pixelSize: 14; font.weight: Font.DemiBold }
                    }
                    Item { Layout.fillWidth: true }
                    Row {
                        spacing: 6
                        Repeater {
                            model: ["Silent", "Standard", "Turbo", "Full"]
                            Rectangle {
                                height: 28; width: fLbl.implicitWidth + 18; radius: 999
                                color: root.activePreset === modelData ? "#f7f2e6" : Qt.rgba(1,1,1,0.05)
                                Text { id: fLbl; anchors.centerIn: parent; text: modelData; font.pixelSize: 11; font.weight: Font.Medium; color: root.activePreset === modelData ? "#090a0d" : "#a1a1aa" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.loadPreset(modelData) }
                            }
                        }
                    }
                }

                Canvas {
                    id: curveCanvas
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    antialiasing: true

                    function mapX(temp) {
                        var padL = 42, padR = 20;
                        return padL + ((temp - 35) / 55.0) * (width - padL - padR);
                    }
                    function mapY(pct) {
                        var padT = 18, padB = 30;
                        return padT + (1.0 - pct / 100.0) * (height - padT - padB);
                    }

                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        var padL = 42, padR = 20, padT = 18, padB = 30;
                        var gw = width - padL - padR, gh = height - padT - padB;

                        // Grid
                        ctx.strokeStyle = "rgba(255,255,255,0.07)";
                        ctx.lineWidth = 1;
                        ctx.fillStyle = "#71717a";
                        ctx.font = "10px 'JetBrains Mono', monospace";
                        for (var p = 0; p <= 100; p += 25) {
                            var gy = mapY(p);
                            ctx.beginPath(); ctx.moveTo(padL, gy); ctx.lineTo(width - padR, gy); ctx.stroke();
                            ctx.fillText(p + "%", 6, gy + 3);
                        }
                        for (var i = 0; i < root.curvePoints.length; i++) {
                            var gx = mapX(root.curvePoints[i].temp);
                            ctx.beginPath(); ctx.moveTo(gx, padT); ctx.lineTo(gx, height - padB); ctx.stroke();
                            ctx.fillText(root.curvePoints[i].temp + "°C", gx - 12, height - 10);
                        }

                        // Area fill
                        ctx.fillStyle = "rgba(56, 189, 248, 0.14)";
                        ctx.beginPath();
                        ctx.moveTo(mapX(root.curvePoints[0].temp), height - padB);
                        for (var j = 0; j < root.curvePoints.length; j++) {
                            ctx.lineTo(mapX(root.curvePoints[j].temp), mapY(root.curvePoints[j].pct));
                        }
                        ctx.lineTo(mapX(root.curvePoints[root.curvePoints.length - 1].temp), height - padB);
                        ctx.closePath();
                        ctx.fill();

                        // Curve line
                        ctx.strokeStyle = "#38bdf8";
                        ctx.lineWidth = 2.5;
                        ctx.beginPath();
                        for (var k = 0; k < root.curvePoints.length; k++) {
                            var px = mapX(root.curvePoints[k].temp);
                            var py = mapY(root.curvePoints[k].pct);
                            if (k === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
                        }
                        ctx.stroke();

                        // Draggable Nodes
                        for (var m = 0; m < root.curvePoints.length; m++) {
                            var nx = mapX(root.curvePoints[m].temp);
                            var ny = mapY(root.curvePoints[m].pct);
                            ctx.fillStyle = root.dragIndex === m ? "#fb7185" : "#f7f2e6";
                            ctx.beginPath(); ctx.arc(nx, ny, 7, 0, Math.PI * 2); ctx.fill();
                            ctx.strokeStyle = "#38bdf8"; ctx.lineWidth = 2; ctx.stroke();
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: (mouse) => {
                            var best = -1, bestD = 24;
                            for (var i = 0; i < root.curvePoints.length; i++) {
                                var dx = mouse.x - curveCanvas.mapX(root.curvePoints[i].temp);
                                var dy = mouse.y - curveCanvas.mapY(root.curvePoints[i].pct);
                                var d = Math.sqrt(dx * dx + dy * dy);
                                if (d < bestD) { bestD = d; best = i; }
                            }
                            root.dragIndex = best;
                        }
                        onPositionChanged: (mouse) => {
                            if (root.dragIndex < 0) return;
                            var padT = 18, padB = 30;
                            var pct = Math.round((1.0 - (mouse.y - padT) / Math.max(1, curveCanvas.height - padT - padB)) * 100);
                            pct = Math.max(0, Math.min(100, pct));
                            var arr = root.curvePoints.slice();
                            arr[root.dragIndex] = { temp: arr[root.dragIndex].temp, pct: pct };
                            root.curvePoints = arr;
                            curveCanvas.requestPaint();
                        }
                        onReleased: {
                            if (root.dragIndex >= 0) {
                                root.dragIndex = -1;
                                curveCanvas.requestPaint();
                                backend.applyFanCurve("Custom", root.curvePoints);
                            }
                        }
                    }
                }
            }
        }

        // RIGHT: CPU SPL/SPPT & GPU Overclock Sliders
        GlassCard {
            Layout.preferredWidth: 320
            Layout.fillHeight: true
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14

                ColumnLayout {
                    spacing: 2
                    Text { text: "OVERCLOCK & LÍMITES TDP"; color: "#71717a"; font.pixelSize: 10; font.letterSpacing: 1.2; font.bold: true }
                    Text { text: "ryzenadj / amdgpu / nvidia"; color: "#f7f2e6"; font.pixelSize: 13; font.weight: Font.DemiBold }
                }

                // CPU SPL
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "CPU SPL (Sustained)"; color: "#d4d4d8"; font.pixelSize: 12; Layout.fillWidth: true }
                        Text { text: root.cpuSpl + " W"; color: "#38bdf8"; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                    }
                    Slider { Layout.fillWidth: true; from: 15; to: 85; stepSize: 1; value: root.cpuSpl; onMoved: root.cpuSpl = Math.round(value) }
                }

                // CPU SPPT
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "CPU SPPT (Boost)"; color: "#d4d4d8"; font.pixelSize: 12; Layout.fillWidth: true }
                        Text { text: root.cpuSppt + " W"; color: "#38bdf8"; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                    }
                    Slider { Layout.fillWidth: true; from: 25; to: 115; stepSize: 1; value: root.cpuSppt; onMoved: root.cpuSppt = Math.round(value) }
                }

                // GPU Core Offset
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "GPU Core Offset"; color: "#d4d4d8"; font.pixelSize: 12; Layout.fillWidth: true }
                        Text { text: "+" + root.gpuCoreOffset + " MHz"; color: "#fb7185"; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                    }
                    Slider { Layout.fillWidth: true; from: 0; to: 220; stepSize: 10; value: root.gpuCoreOffset; onMoved: root.gpuCoreOffset = Math.round(value) }
                }

                // GPU VRAM Offset
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "GPU VRAM Offset"; color: "#d4d4d8"; font.pixelSize: 12; Layout.fillWidth: true }
                        Text { text: "+" + root.gpuMemOffset + " MHz"; color: "#fb7185"; font.family: "JetBrains Mono"; font.pixelSize: 12 }
                    }
                    Slider { Layout.fillWidth: true; from: 0; to: 500; stepSize: 25; value: root.gpuMemOffset; onMoved: root.gpuMemOffset = Math.round(value) }
                }

                Item { Layout.fillHeight: true }

                Rectangle {
                    Layout.fillWidth: true; height: 38; radius: 999; color: "#f7f2e6"
                    Text { anchors.centerIn: parent; text: "Aplicar Límites Hardware"; color: "#090a0d"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: backend.applyPowerLimits(root.cpuSpl, root.cpuSppt, root.gpuCoreOffset, root.gpuMemOffset)
                    }
                }
            }
        }
    }
}

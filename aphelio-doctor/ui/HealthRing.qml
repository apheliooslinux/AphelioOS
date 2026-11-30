import QtQuick

Item {
    id: root
    property real progress: 0.0   // 0..100
    property bool spinning: false
    property bool completedPulse: false
    property color ringColor: "#34d399"
    property color trackColor: Qt.rgba(1, 1, 1, 0.08)
    property real strokeWidth: 3.5
    property real spinAngle: 0.0
    property real pulseVal: 0.0

    implicitWidth: 172
    implicitHeight: 172

    Behavior on progress {
        NumberAnimation { duration: 750; easing.type: Easing.OutCubic }
    }

    NumberAnimation on spinAngle {
        running: root.spinning
        from: 0
        to: Math.PI * 2
        duration: 1050
        loops: Animation.Infinite
    }

    SequentialAnimation {
        id: finishAnim
        NumberAnimation { target: root; property: "pulseVal"; from: 0.0; to: 1.0; duration: 450; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "pulseVal"; from: 1.0; to: 0.0; duration: 700; easing.type: Easing.InOutQuad }
    }

    onSpinningChanged: {
        if (!spinning) finishAnim.restart()
        ringCanvas.requestPaint()
    }
    onProgressChanged: ringCanvas.requestPaint()
    onRingColorChanged: ringCanvas.requestPaint()
    onSpinAngleChanged: if (spinning) ringCanvas.requestPaint()
    onPulseValChanged: ringCanvas.requestPaint()

    Canvas {
        id: ringCanvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const cx = width / 2;
            const cy = height / 2;
            const outerR = Math.min(cx, cy) - 6;
            const mainR = outerR - 11;

            // Subtle outer precision ticks (60 ticks)
            const tickCount = 60;
            const activeTicks = root.spinning ? tickCount : Math.round((Math.max(0, Math.min(100, root.progress)) / 100.0) * tickCount);
            ctx.lineWidth = 1.25;
            for (let i = 0; i < tickCount; i++) {
                const ang = -Math.PI / 2 + (i / tickCount) * Math.PI * 2;
                const r1 = outerR - 3;
                const r2 = outerR;
                if (root.spinning) {
                    const diff = ((ang - root.spinAngle + Math.PI * 4) % (Math.PI * 2));
                    ctx.strokeStyle = diff < 1.1 ? "rgba(52, 211, 153, 0.85)" : "rgba(255, 255, 255, 0.08)";
                } else {
                    ctx.strokeStyle = i < activeTicks ? Qt.rgba(root.ringColor.r, root.ringColor.g, root.ringColor.b, 0.45) : "rgba(255, 255, 255, 0.07)";
                }
                ctx.beginPath();
                ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1);
                ctx.lineTo(cx + Math.cos(ang) * r2, cy + Math.sin(ang) * r2);
                ctx.stroke();
            }

            // Completion pulse halo
            if (root.pulseVal > 0.01) {
                ctx.strokeStyle = Qt.rgba(0.204, 0.827, 0.60, (1.0 - root.pulseVal) * 0.55);
                ctx.lineWidth = 2.0;
                ctx.beginPath();
                ctx.arc(cx, cy, mainR + root.pulseVal * 10, 0, Math.PI * 2);
                ctx.stroke();
            }

            // Inner track
            ctx.lineWidth = root.strokeWidth;
            ctx.lineCap = "round";
            ctx.strokeStyle = root.trackColor;
            ctx.beginPath();
            ctx.arc(cx, cy, mainR, 0, Math.PI * 2);
            ctx.stroke();

            if (root.spinning) {
                // Primary emerald sweep
                ctx.strokeStyle = "#34d399";
                ctx.lineWidth = root.strokeWidth + 0.5;
                ctx.beginPath();
                ctx.arc(cx, cy, mainR, root.spinAngle - Math.PI / 2, root.spinAngle - Math.PI / 2 + Math.PI * 0.72);
                ctx.stroke();

                // Secondary counter-arc
                ctx.strokeStyle = "rgba(244, 244, 245, 0.35)";
                ctx.lineWidth = 1.75;
                ctx.beginPath();
                ctx.arc(cx, cy, mainR - 8, -root.spinAngle, -root.spinAngle + Math.PI * 0.45);
                ctx.stroke();
            } else {
                const pct = Math.max(0, Math.min(100, root.progress)) / 100.0;
                if (pct > 0.005) {
                    // Soft glow under arc
                    ctx.strokeStyle = Qt.rgba(root.ringColor.r, root.ringColor.g, root.ringColor.b, 0.16);
                    ctx.lineWidth = root.strokeWidth + 5;
                    ctx.beginPath();
                    ctx.arc(cx, cy, mainR, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * pct);
                    ctx.stroke();

                    // Main progress arc
                    ctx.strokeStyle = root.ringColor;
                    ctx.lineWidth = root.strokeWidth;
                    ctx.beginPath();
                    ctx.arc(cx, cy, mainR, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * pct);
                    ctx.stroke();
                }
            }
        }
    }
}

import QtQuick
import ".."

Item {
    id: root

    property real drawProgress: 1.0       // 0..1 progressive stroke draw-in
    property real orbitProgress: 0.0      // 0..1 planet 360° sweep
    property bool showWordmark: true
    property real emblemScale: 1.0
    property var _pendingCallback: null

    implicitWidth: 220
    implicitHeight: showWordmark ? 260 : 190
    scale: emblemScale

    Behavior on emblemScale {
        NumberAnimation { duration: 1050; easing.type: Easing.OutCubic }
    }

    onDrawProgressChanged: emblemCanvas.requestPaint()
    onOrbitProgressChanged: emblemCanvas.requestPaint()

    NumberAnimation {
        id: drawAnim
        target: root
        property: "drawProgress"
        from: 0.0
        to: 1.0
        duration: 1150
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: orbitAnim
        target: root
        property: "orbitProgress"
        from: 0.0
        to: 1.0
        duration: 1050
        easing.type: Easing.InOutCubic
        onStopped: {
            if (root.orbitProgress >= 0.99) {
                root.orbitProgress = 0.0;
                if (root._pendingCallback) {
                    const cb = root._pendingCallback;
                    root._pendingCallback = null;
                    cb();
                }
            }
        }
    }

    function playIntroDraw() {
        drawProgress = 0.0;
        drawAnim.restart();
    }

    function runPlanetOrbit(durationMs, callback) {
        _pendingCallback = callback || null;
        orbitAnim.duration = durationMs > 0 ? durationMs : 1050;
        orbitProgress = 0.0;
        orbitAnim.restart();
    }

    Canvas {
        id: emblemCanvas
        width: 220
        height: 190
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            const cx = 110, cy = 100, rx = 82, ry = 32;
            const tilt = (-37 * Math.PI) / 180;
            const cosT = Math.cos(tilt), sinT = Math.sin(tilt);
            const dp = Math.max(0.0, Math.min(1.0, root.drawProgress));
            const t = Math.max(0.0, Math.min(1.0, root.orbitProgress));

            function orbitPoint(theta) {
                const lx = rx * Math.cos(theta);
                const ly = ry * Math.sin(theta);
                return {
                    x: cx + lx * cosT - ly * sinT,
                    y: cy + lx * sinT + ly * cosT
                };
            }

            // 1. Back Arc of Elliptical Orbit
            ctx.save();
            ctx.globalAlpha = 0.72 * dp;
            ctx.strokeStyle = "#8ea3bf";
            ctx.lineWidth = 2.1;
            ctx.lineCap = "round";
            ctx.beginPath();
            const backSteps = Math.max(2, Math.round(48 * dp));
            for (let i = 0; i <= backSteps; i++) {
                const th = Math.PI + (i / 48) * Math.PI;
                const pt = orbitPoint(th);
                if (i === 0) ctx.moveTo(pt.x, pt.y);
                else ctx.lineTo(pt.x, pt.y);
            }
            ctx.stroke();
            ctx.restore();

            // 2. Geometric 'A' Outer Frame (M 60 156 -> 110 26 -> 160 156 -> 130 116)
            ctx.save();
            const aGrad = ctx.createLinearGradient(58, 24, 162, 158);
            aGrad.addColorStop(0.0, "#f7f2e6");
            aGrad.addColorStop(0.52, "#ece6d8");
            aGrad.addColorStop(1.0, "#7c93b2");
            ctx.strokeStyle = aGrad;
            ctx.lineWidth = 4.5;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.globalAlpha = 0.15 + 0.85 * dp;

            const segs = [
                { x1: 60, y1: 156, x2: 110, y2: 26, len: 139.3 },
                { x1: 110, y1: 26, x2: 160, y2: 156, len: 139.3 },
                { x1: 160, y1: 156, x2: 130, y2: 116, len: 50.0 }
            ];
            let rem = 328.6 * dp;
            ctx.beginPath();
            ctx.moveTo(60, 156);
            for (let s = 0; s < segs.length && rem > 0; s++) {
                const seg = segs[s];
                const f = Math.min(1.0, rem / seg.len);
                ctx.lineTo(seg.x1 + (seg.x2 - seg.x1) * f, seg.y1 + (seg.y2 - seg.y1) * f);
                rem -= seg.len;
            }
            ctx.stroke();

            // 3. Inner Diagonal Core Stem (M 60 156 -> 106 108)
            ctx.strokeStyle = "#f7f2e6";
            ctx.lineWidth = 4.4;
            ctx.beginPath();
            ctx.moveTo(60, 156);
            ctx.lineTo(60 + (106 - 60) * dp, 156 + (108 - 156) * dp);
            ctx.stroke();
            ctx.restore();

            // 4. Central Aphelion Core Node (pulses during orbit)
            const coreR = 5.6 + Math.sin(t * Math.PI) * 2.3;
            ctx.save();
            ctx.fillStyle = "rgba(247, 242, 230, 0.22)";
            ctx.beginPath();
            ctx.arc(107, 107, coreR + 3.5, 0, Math.PI * 2);
            ctx.fill();
            ctx.fillStyle = "#f7f2e6";
            ctx.beginPath();
            ctx.arc(107, 107, coreR, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();

            // 5. Front Arc of Elliptical Orbit
            ctx.save();
            const fGrad = ctx.createLinearGradient(28, 158, 192, 34);
            fGrad.addColorStop(0.0, "#f7f2e6");
            fGrad.addColorStop(0.5, "#9fb4cf");
            fGrad.addColorStop(1.0, "#7c93b2");
            ctx.strokeStyle = fGrad;
            ctx.lineWidth = 2.6;
            ctx.lineCap = "round";
            ctx.globalAlpha = dp;
            ctx.beginPath();
            const frontSteps = Math.max(2, Math.round(48 * dp));
            for (let i = 0; i <= frontSteps; i++) {
                const th = (i / 48) * Math.PI;
                const pt = orbitPoint(th);
                if (i === 0) ctx.moveTo(pt.x, pt.y);
                else ctx.lineTo(pt.x, pt.y);
            }
            ctx.stroke();
            ctx.restore();

            // 6. Luminous Orbiting Trail + Planet Node
            const startAngle = -0.44;
            const theta = startAngle + t * Math.PI * 2;
            const p = orbitPoint(theta);
            const trailAlpha = Math.sin(t * Math.PI) * 0.75;

            if (trailAlpha > 0.02) {
                const p2 = orbitPoint(theta - 0.32);
                ctx.fillStyle = Qt.rgba(0.486, 0.576, 0.698, trailAlpha * 0.4);
                ctx.beginPath();
                ctx.arc(p2.x, p2.y, 2.3, 0, Math.PI * 2);
                ctx.fill();

                const p1 = orbitPoint(theta - 0.16);
                ctx.fillStyle = Qt.rgba(0.624, 0.706, 0.812, trailAlpha * 0.75);
                ctx.beginPath();
                ctx.arc(p1.x, p1.y, 3.4, 0, Math.PI * 2);
                ctx.fill();
            }

            // Planet halo + outer + ivory core
            ctx.fillStyle = "rgba(124, 147, 178, 0.28)";
            ctx.beginPath();
            ctx.arc(p.x, p.y, 8.8, 0, Math.PI * 2);
            ctx.fill();

            ctx.fillStyle = "#7c93b2";
            ctx.beginPath();
            ctx.arc(p.x, p.y, 5.6, 0, Math.PI * 2);
            ctx.fill();

            ctx.fillStyle = "#f7f2e6";
            ctx.beginPath();
            ctx.arc(p.x, p.y, 2.3, 0, Math.PI * 2);
            ctx.fill();
        }
    }

    FontLoader {
        id: emblemAnurati
        source: Qt.resolvedUrl("../assets/fonts/Anurati-Regular.otf")
    }

    Column {
        visible: root.showWordmark
        anchors.top: emblemCanvas.bottom
        anchors.topMargin: 2
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "APHELIO"
            color: "#ffffff"
            font.family: emblemAnurati.status === FontLoader.Ready ? emblemAnurati.name : Theme.fontSans
            font.pixelSize: 28
            font.letterSpacing: 7
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "O S"
            color: "#cbd5e1"
            font.family: Theme.fontMono
            font.pixelSize: 10
            font.letterSpacing: 6
        }
    }
}

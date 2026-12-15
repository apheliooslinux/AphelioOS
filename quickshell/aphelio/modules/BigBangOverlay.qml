import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: bbWin

    visible: Theme.bigBangPhase !== "none"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "aphelio-bigbang"

    property real progress: 0.0
    property var particles: []
    signal implosionCompleted()

    function initParticles() {
        const list = [];
        for (let i = 0; i < 84; i++) {
            const ang = (i / 84) * Math.PI * 2 + (Math.random() - 0.5) * 0.25;
            const dist = 0.35 + Math.random() * 0.75;
            const sz = 1.4 + Math.random() * 2.8;
            const kind = i % 3;
            list.push({ a: ang, d: dist, s: sz, k: kind, spin: (Math.random() - 0.5) * 2.4 });
        }
        particles = list;
    }

    onProgressChanged: bbCanvas.requestPaint()

    onVisibleChanged: {
        if (visible) {
            if (particles.length === 0) initParticles();
            progress = 0.0;
            if (Theme.bigBangPhase === "implode") {
                implodeAnim.restart();
            } else if (Theme.bigBangPhase === "explode") {
                explodeAnim.restart();
            }
        }
    }

    NumberAnimation {
        id: implodeAnim
        target: bbWin
        property: "progress"
        from: 0.0
        to: 1.0
        duration: 680
        easing.type: Easing.InOutCubic
        onStopped: {
            if (Theme.bigBangPhase === "implode" && bbWin.progress >= 0.99) {
                bbWin.implosionCompleted();
            }
        }
    }

    SequentialAnimation {
        id: explodeAnim
        PropertyAction { target: bbWin; property: "progress"; value: 0.0 }
        // Breve pausa opaca para que el nuevo compositor y el wallpaper terminen su primer frame sin flash
        PauseAnimation { duration: 220 }
        NumberAnimation {
            target: bbWin
            property: "progress"
            from: 0.0
            to: 1.0
            duration: 860
            easing.type: Easing.OutQuart
        }
        onStopped: {
            if (Theme.bigBangPhase === "explode" && bbWin.progress >= 0.99) {
                Theme.bigBangPhase = "none";
            }
        }
    }

    // Velo cósmico profundo sin destellos blancos agresivos
    Rectangle {
        anchors.fill: parent
        color: "#04060c"
        opacity: Theme.bigBangPhase === "implode"
            ? Math.min(1.0, Math.pow(bbWin.progress, 0.8))
            : (Theme.bigBangPhase === "explode" ? Math.max(0.0, 1.0 - Math.pow(bbWin.progress, 1.15)) : 0.0)
    }

    Canvas {
        id: bbCanvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (Theme.bigBangPhase === "none") return;

            const cx = width / 2;
            const cy = height / 2;
            const maxR = Math.hypot(cx, cy);
            const p = bbWin.progress;
            const isImp = (Theme.bigBangPhase === "implode");

            const acc = Theme.accent;
            const accL = Theme.accentLight;
            const colA = "rgba(" + Math.round(acc.r * 255) + "," + Math.round(acc.g * 255) + "," + Math.round(acc.b * 255) + ",";
            const colL = "rgba(" + Math.round(accL.r * 255) + "," + Math.round(accL.g * 255) + "," + Math.round(accL.b * 255) + ",";

            // 1. Portal orbital suave (sin flash blanco)
            const t = isImp ? (1.0 - p) : p;
            const ringR = Math.max(8, maxR * Math.pow(t, 0.78));
            const ringAlpha = isImp ? (0.55 * Math.sin(p * Math.PI)) : ((1.0 - p) * 0.65);

            const halo = ctx.createRadialGradient(cx, cy, Math.max(1, ringR * 0.65), cx, cy, ringR * 1.25);
            halo.addColorStop(0.0, "rgba(0,0,0,0)");
            halo.addColorStop(0.5, colA + (ringAlpha * 0.45) + ")");
            halo.addColorStop(0.85, colL + (ringAlpha * 0.75) + ")");
            halo.addColorStop(1.0, "rgba(0,0,0,0)");
            ctx.fillStyle = halo;
            ctx.beginPath();
            ctx.arc(cx, cy, ringR * 1.25, 0, Math.PI * 2);
            ctx.fill();

            ctx.strokeStyle = colL + ringAlpha + ")";
            ctx.lineWidth = Math.max(1.5, isImp ? (2 + 6 * p) : (10 * (1.0 - p)));
            ctx.beginPath();
            ctx.arc(cx, cy, ringR, 0, Math.PI * 2);
            ctx.stroke();

            // Segundo anillo orbital interno
            const innerR = Math.max(4, ringR * 0.52);
            ctx.strokeStyle = colA + (ringAlpha * 0.6) + ")";
            ctx.lineWidth = 1.5;
            ctx.beginPath();
            ctx.arc(cx, cy, innerR, 0, Math.PI * 2);
            ctx.stroke();

            // 2. Estelas estelares suaves (warp streaks)
            const pts = bbWin.particles;
            for (let i = 0; i < pts.length; i++) {
                const st = pts[i];
                const r = isImp
                    ? maxR * st.d * Math.pow(1.0 - p, 1.25)
                    : maxR * st.d * Math.pow(p, 0.75);
                const rTail = isImp
                    ? Math.min(maxR, r + 28 * p)
                    : Math.max(0, r - 36 * (1.0 - p));
                const ang = st.a + (isImp ? p * st.spin * 0.35 : (1.0 - p) * st.spin * 0.25);
                const x1 = cx + Math.cos(ang) * r;
                const y1 = cy + Math.sin(ang) * r;
                const x2 = cx + Math.cos(ang) * rTail;
                const y2 = cy + Math.sin(ang) * rTail;
                const alpha = isImp ? (0.75 * Math.sin(p * Math.PI * 0.92)) : (0.85 * (1.0 - p));

                ctx.strokeStyle = st.k === 0
                    ? ("rgba(226,232,240," + alpha + ")")
                    : (st.k === 1 ? (colL + alpha + ")") : (colA + alpha + ")"));
                ctx.lineWidth = st.s * 0.85;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.moveTo(x1, y1);
                ctx.lineTo(x2, y2);
                ctx.stroke();
            }
        }
    }
}

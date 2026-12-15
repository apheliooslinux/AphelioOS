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
        duration: 780
        easing.type: Easing.InCubic
        onStopped: {
            if (Theme.bigBangPhase === "implode" && bbWin.progress >= 0.99) {
                bbWin.implosionCompleted();
            }
        }
    }

    NumberAnimation {
        id: explodeAnim
        target: bbWin
        property: "progress"
        from: 0.0
        to: 1.0
        duration: 960
        easing.type: Easing.OutExpo
        onStopped: {
            if (Theme.bigBangPhase === "explode" && bbWin.progress >= 0.99) {
                Theme.bigBangPhase = "none";
            }
        }
    }

    // Fondo cósmico que se cierra a negro en implosión o se disuelve en explosión
    Rectangle {
        anchors.fill: parent
        color: "#020305"
        opacity: Theme.bigBangPhase === "implode"
            ? Math.min(1.0, bbWin.progress * 1.15)
            : (Theme.bigBangPhase === "explode" ? Math.max(0.0, 1.0 - Math.pow(bbWin.progress, 0.75)) : 0.0)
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

            // 1. Onda de choque / singularidad central
            if (isImp) {
                const ringR = maxR * (1.0 - p);
                ctx.strokeStyle = colL + (0.65 * Math.sin(p * Math.PI)) + ")";
                ctx.lineWidth = 3 + 10 * p;
                ctx.beginPath();
                ctx.arc(cx, cy, Math.max(2, ringR), 0, Math.PI * 2);
                ctx.stroke();

                const coreR = 6 + 48 * Math.pow(p, 2.2);
                const grad = ctx.createRadialGradient(cx, cy, 0, cx, cy, coreR * 2.4);
                grad.addColorStop(0.0, "rgba(255,255,255," + Math.min(1.0, p * 1.2) + ")");
                grad.addColorStop(0.4, colL + (0.75 * p) + ")");
                grad.addColorStop(1.0, "rgba(0,0,0,0)");
                ctx.fillStyle = grad;
                ctx.beginPath();
                ctx.arc(cx, cy, coreR * 2.4, 0, Math.PI * 2);
                ctx.fill();
            } else {
                const waveR = maxR * Math.pow(p, 0.72);
                const waveAlpha = Math.max(0.0, (1.0 - p) * 0.88);
                ctx.strokeStyle = colL + waveAlpha + ")";
                ctx.lineWidth = Math.max(1.5, 22 * (1.0 - p));
                ctx.beginPath();
                ctx.arc(cx, cy, Math.max(4, waveR), 0, Math.PI * 2);
                ctx.stroke();

                const flashR = 140 * (1.0 - p) + 12;
                const fGrad = ctx.createRadialGradient(cx, cy, 0, cx, cy, flashR * 2);
                fGrad.addColorStop(0.0, "rgba(255,255,255," + (1.0 - p) + ")");
                fGrad.addColorStop(0.45, colA + ((1.0 - p) * 0.7) + ")");
                fGrad.addColorStop(1.0, "rgba(0,0,0,0)");
                ctx.fillStyle = fGrad;
                ctx.beginPath();
                ctx.arc(cx, cy, flashR * 2, 0, Math.PI * 2);
                ctx.fill();
            }

            // 2. Partículas estelares en espiral / estallido
            const pts = bbWin.particles;
            for (let i = 0; i < pts.length; i++) {
                const st = pts[i];
                const r = isImp
                    ? maxR * st.d * Math.pow(1.0 - p, 1.35)
                    : maxR * st.d * Math.pow(p, 0.68);
                const ang = st.a + (isImp ? p * st.spin : (1.0 - p) * st.spin * 0.5);
                const x = cx + Math.cos(ang) * r;
                const y = cy + Math.sin(ang) * r;
                const alpha = isImp ? Math.sin(p * Math.PI * 0.9) : (1.0 - p);
                ctx.fillStyle = st.k === 0
                    ? ("rgba(255,255,255," + alpha + ")")
                    : (st.k === 1 ? (colL + alpha + ")") : (colA + alpha + ")"));
                ctx.beginPath();
                ctx.arc(x, y, st.s * (isImp ? (1.0 + p * 0.6) : (1.3 - p * 0.5)), 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }
}

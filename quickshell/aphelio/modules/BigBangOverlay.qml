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
    property var stars: []
    signal implosionCompleted()

    function initStars() {
        const list = [];
        for (let i = 0; i < 90; i++) {
            list.push({
                x: Math.random(),
                y: Math.random(),
                r: 0.7 + Math.random() * 1.9,
                a: 0.25 + Math.random() * 0.65,
                tint: i % 4
            });
        }
        stars = list;
    }

    function drawGear(ctx, cx, cy, rOuter, rInner, teeth, rot, strokeCol, fillCol, spokeCount) {
        const step = (Math.PI * 2) / teeth;
        const toothDepth = Math.max(6, (rOuter - rInner) * 0.22);
        const rBase = rOuter - toothDepth;

        ctx.save();
        ctx.translate(cx, cy);
        ctx.rotate(rot);

        // Dientes del engranaje
        ctx.beginPath();
        for (let i = 0; i < teeth; i++) {
            const a0 = i * step;
            const a1 = a0 + step * 0.22;
            const a2 = a0 + step * 0.34;
            const a3 = a0 + step * 0.66;
            const a4 = a0 + step * 0.78;
            if (i === 0) ctx.moveTo(Math.cos(a0) * rBase, Math.sin(a0) * rBase);
            else ctx.lineTo(Math.cos(a0) * rBase, Math.sin(a0) * rBase);
            ctx.lineTo(Math.cos(a1) * rBase, Math.sin(a1) * rBase);
            ctx.lineTo(Math.cos(a2) * rOuter, Math.sin(a2) * rOuter);
            ctx.lineTo(Math.cos(a3) * rOuter, Math.sin(a3) * rOuter);
            ctx.lineTo(Math.cos(a4) * rBase, Math.sin(a4) * rBase);
        }
        ctx.closePath();
        ctx.fillStyle = fillCol;
        ctx.fill();
        ctx.lineWidth = 1.8;
        ctx.strokeStyle = strokeCol;
        ctx.stroke();

        // Aro interior recortado visualmente
        ctx.beginPath();
        ctx.arc(0, 0, rInner, 0, Math.PI * 2);
        ctx.strokeStyle = strokeCol;
        ctx.lineWidth = 1.4;
        ctx.stroke();

        // Radios orbitales
        if (spokeCount > 0) {
            for (let s = 0; s < spokeCount; s++) {
                const sa = (s / spokeCount) * Math.PI * 2;
                ctx.beginPath();
                ctx.moveTo(Math.cos(sa) * (rInner * 0.28), Math.sin(sa) * (rInner * 0.28));
                ctx.lineTo(Math.cos(sa) * rInner, Math.sin(sa) * rInner);
                ctx.strokeStyle = strokeCol;
                ctx.lineWidth = 1.4;
                ctx.stroke();
            }
        }

        ctx.restore();
    }

    onProgressChanged: bbCanvas.requestPaint()

    onVisibleChanged: {
        if (visible) {
            if (stars.length === 0) initStars();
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
        duration: 1350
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
        // Pausa opaca inicial para que compositor + wallpaper terminen su primer frame sin flash
        PauseAnimation { duration: 420 }
        NumberAnimation {
            target: bbWin
            property: "progress"
            from: 0.0
            to: 1.0
            duration: 1950
            easing.type: Easing.InOutCubic
        }
        onStopped: {
            if (Theme.bigBangPhase === "explode" && bbWin.progress >= 0.99) {
                Theme.bigBangPhase = "none";
            }
        }
    }

    // Ocultar el puntero durante toda la transición
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
    }

    // Velo de universo profundo (#04060c)
    Rectangle {
        anchors.fill: parent
        color: "#04060c"
        opacity: Theme.bigBangPhase === "implode"
            ? Math.min(1.0, Math.pow(bbWin.progress, 0.72))
            : (Theme.bigBangPhase === "explode" ? Math.max(0.0, 1.0 - Math.pow(bbWin.progress, 1.25)) : 0.0)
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
            const p = bbWin.progress;
            const isImp = (Theme.bigBangPhase === "implode");

            const acc = Theme.accent;
            const accL = Theme.accentLight;
            const colA = "rgba(" + Math.round(acc.r * 255) + "," + Math.round(acc.g * 255) + "," + Math.round(acc.b * 255) + ",";
            const colL = "rgba(" + Math.round(accL.r * 255) + "," + Math.round(accL.g * 255) + "," + Math.round(accL.b * 255) + ",";

            const uiAlpha = isImp
                ? Math.min(1.0, Math.sin(p * Math.PI * 0.5) * 1.15)
                : Math.max(0.0, 1.0 - Math.pow(p, 0.95));

            // 1. Campo estelar profundo
            const st = bbWin.stars;
            for (let i = 0; i < st.length; i++) {
                const s = st[i];
                const alpha = s.a * uiAlpha;
                ctx.fillStyle = s.tint === 0
                    ? ("rgba(241,245,249," + alpha + ")")
                    : (s.tint === 1 ? (colL + alpha + ")") : (colA + alpha + ")"));
                ctx.beginPath();
                ctx.arc(s.x * width, s.y * height, s.r, 0, Math.PI * 2);
                ctx.fill();
            }

            // 2. Nebulosa central suave
            const baseR = Math.min(width, height) * 0.34;
            const gearScale = isImp ? (1.28 - 0.28 * p) : (1.0 + 0.42 * p);
            const nebR = baseR * gearScale * 1.45;
            const neb = ctx.createRadialGradient(cx, cy, 4, cx, cy, nebR);
            neb.addColorStop(0.0, colL + (0.24 * uiAlpha) + ")");
            neb.addColorStop(0.5, colA + (0.14 * uiAlpha) + ")");
            neb.addColorStop(1.0, "rgba(0,0,0,0)");
            ctx.fillStyle = neb;
            ctx.beginPath();
            ctx.arc(cx, cy, nebR, 0, Math.PI * 2);
            ctx.fill();

            // 3. Engranajes cósmicos entrelazados (Astrolabio del Universo)
            const spin = isImp ? (p * Math.PI * 0.75) : (Math.PI * 0.75 + p * Math.PI * 0.95);

            // Anillo exterior graduado
            ctx.save();
            ctx.translate(cx, cy);
            ctx.rotate(-spin * 0.35);
            const ringR = baseR * 1.18 * gearScale;
            ctx.strokeStyle = colA + (0.45 * uiAlpha) + ")";
            ctx.lineWidth = 1.5;
            ctx.setLineDash([8, 10]);
            ctx.beginPath();
            ctx.arc(0, 0, ringR, 0, Math.PI * 2);
            ctx.stroke();
            ctx.setLineDash([]);
            ctx.restore();

            // Engranaje Mayor (24 dientes, horario)
            drawGear(
                ctx, cx, cy,
                baseR * 0.98 * gearScale,
                baseR * 0.72 * gearScale,
                24, spin,
                colL + (0.78 * uiAlpha) + ")",
                colA + (0.08 * uiAlpha) + ")",
                6
            );

            // Engranaje Planetario Medio (16 dientes, antihorario)
            drawGear(
                ctx, cx, cy,
                baseR * 0.64 * gearScale,
                baseR * 0.44 * gearScale,
                16, -spin * 1.5,
                colA + (0.85 * uiAlpha) + ")",
                colL + (0.12 * uiAlpha) + ")",
                4
            );

            // Engranaje Núcleo (10 dientes, horario rápido)
            drawGear(
                ctx, cx, cy,
                baseR * 0.36 * gearScale,
                baseR * 0.20 * gearScale,
                10, spin * 2.2,
                "rgba(241,245,249," + (0.9 * uiAlpha) + ")",
                colL + (0.22 * uiAlpha) + ")",
                3
            );

            // Núcleo luminoso central
            const coreR = Math.max(4, baseR * 0.08 * gearScale);
            ctx.fillStyle = "rgba(248,250,252," + (0.92 * uiAlpha) + ")";
            ctx.beginPath();
            ctx.arc(cx, cy, coreR, 0, Math.PI * 2);
            ctx.fill();
        }
    }
}

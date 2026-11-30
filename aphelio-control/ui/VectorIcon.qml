import QtQuick

Canvas {
    id: iconCanvas
    property string name: "dashboard"
    property color strokeColor: "#a1a1aa"
    property real strokeWidth: 1.75

    width: 18
    height: 18
    antialiasing: true

    onNameChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        var s = Math.min(width, height) / 24.0;
        ctx.scale(s, s);
        ctx.strokeStyle = strokeColor.toString();
        ctx.fillStyle = strokeColor.toString();
        ctx.lineWidth = strokeWidth;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        if (name === "dashboard") {
            ctx.beginPath(); ctx.arc(12, 12, 9, 0, Math.PI * 2); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(12, 7); ctx.lineTo(12, 12); ctx.lineTo(15, 14); ctx.stroke();
        } else if (name === "devices") {
            ctx.beginPath(); ctx.roundedRect(2, 4, 13, 10, 2, 2); ctx.stroke();
            ctx.beginPath(); ctx.roundedRect(15, 8, 7, 12, 2, 2); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(6, 18); ctx.lineTo(11, 18); ctx.stroke();
        } else if (name === "fan") {
            ctx.beginPath(); ctx.arc(12, 12, 2.5, 0, Math.PI * 2); ctx.stroke();
            for (var i = 0; i < 4; i++) {
                ctx.save();
                ctx.translate(12, 12);
                ctx.rotate(i * Math.PI / 2);
                ctx.beginPath();
                ctx.moveTo(0, -2.5);
                ctx.quadraticCurveTo(6, -6, 4, -9.5);
                ctx.quadraticCurveTo(0, -10.5, -1.5, -4);
                ctx.stroke();
                ctx.restore();
            }
        } else if (name === "aura") {
            var pts = [[12,2],[15.1,8.3],[22,9.3],[17,14.1],[18.2,21],[12,17.8],[5.8,21],[7,14.1],[2,9.3],[8.9,8.3]];
            ctx.beginPath();
            ctx.moveTo(pts[0][0], pts[0][1]);
            for (var p = 1; p < pts.length; p++) ctx.lineTo(pts[p][0], pts[p][1]);
            ctx.closePath();
            ctx.stroke();
        } else if (name === "visual") {
            ctx.beginPath(); ctx.roundedRect(2, 3, 20, 14, 3, 3); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(8, 21); ctx.lineTo(16, 21); ctx.moveTo(12, 17); ctx.lineTo(12, 21); ctx.stroke();
        } else if (name === "library") {
            ctx.beginPath(); ctx.roundedRect(2, 6, 20, 12, 4, 4); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(6, 12); ctx.lineTo(10, 12); ctx.moveTo(8, 10); ctx.lineTo(8, 14); ctx.stroke();
            ctx.beginPath(); ctx.arc(15.5, 11, 1, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(18, 13, 1, 0, Math.PI * 2); ctx.fill();
        } else if (name === "kernel") {
            ctx.beginPath(); ctx.roundedRect(4, 4, 16, 16, 3, 3); ctx.stroke();
            ctx.beginPath(); ctx.roundedRect(9, 9, 6, 6, 1, 1); ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(9, 1); ctx.lineTo(9, 4); ctx.moveTo(15, 1); ctx.lineTo(15, 4);
            ctx.moveTo(9, 20); ctx.lineTo(9, 23); ctx.moveTo(15, 20); ctx.lineTo(15, 23);
            ctx.stroke();
        } else if (name === "logo") {
            ctx.save();
            ctx.translate(12, 12);
            ctx.rotate(-37 * Math.PI / 180);
            ctx.beginPath();
            ctx.ellipse(-9, -3.5, 18, 7);
            ctx.stroke();
            ctx.restore();
            ctx.strokeStyle = "#f7f2e6";
            ctx.lineWidth = 2.0;
            ctx.beginPath();
            ctx.moveTo(6.5, 17.5); ctx.lineTo(12, 4); ctx.lineTo(17.5, 17.5); ctx.lineTo(14, 13.5);
            ctx.moveTo(6.5, 17.5); ctx.lineTo(11.5, 12.5);
            ctx.stroke();
        } else if (name === "min") {
            ctx.beginPath(); ctx.moveTo(6, 12); ctx.lineTo(18, 12); ctx.stroke();
        } else if (name === "max") {
            ctx.beginPath(); ctx.roundedRect(5, 5, 14, 14, 3, 3); ctx.stroke();
        } else if (name === "close") {
            ctx.beginPath(); ctx.moveTo(6, 6); ctx.lineTo(18, 18); ctx.moveTo(18, 6); ctx.lineTo(6, 18); ctx.stroke();
        }
    }
}

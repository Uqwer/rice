// Minimal monochrome ASCII math background for the lock screen.
// Pure black canvas, white Departure Mono glyphs, a slowly tumbling torus
// shaded with density characters, sparse drifting math symbols and an
// ASCII formula ticker along the bottom.

import QtQuick

Item {
    id: root

    property bool animate: true

    Rectangle {
        anchors.fill: parent
        color: "#000000"
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        renderStrategy: Canvas.Cooperative

        property real t: 0
        property var glyphs: []
        property int cols: 0
        property int rows: 0
        property real cellW: 0
        property real cellH: 0
        property real cellAspect: 0.5
        property int fontPx: 20
        property int formulaPx: 15
        property var uCos: []
        property var uSin: []
        property var vCos: []
        property var vSin: []

        readonly property string shadeChars: " .:-=+*#%@"
        readonly property var formulas: [
            "exp(i*pi) + 1 = 0",
            "int_0^inf exp(-x^2) dx = sqrt(pi)/2",
            "zeta(s) = sum n^(-s)",
            "e = lim (1 + 1/n)^n",
            "F(w) = int f(t) exp(-i w t) dt",
            "sum_{k=0}^n C(n,k) = 2^n",
            "d/dx exp(x) = exp(x)",
            "a^2 + b^2 = c^2"
        ]

        function buildTorusTables() {
            var nu = 120;
            var nv = 56;
            var uc = new Array(nu), us = new Array(nu);
            var vc = new Array(nv), vs = new Array(nv);
            for (var i = 0; i < nu; i++) {
                var u = i / nu * Math.PI * 2;
                uc[i] = Math.cos(u);
                us[i] = Math.sin(u);
            }
            for (var j = 0; j < nv; j++) {
                var v = j / nv * Math.PI * 2;
                vc[j] = Math.cos(v);
                vs[j] = Math.sin(v);
            }
            uCos = uc;
            uSin = us;
            vCos = vc;
            vSin = vs;
        }

        function rebuild() {
            if (width <= 0 || height <= 0)
                return;
            fontPx = Math.max(18, Math.min(38, Math.round(height / 40)));
            formulaPx = Math.max(14, Math.round(fontPx * 0.58));
            cellW = fontPx * 0.6;
            cellH = fontPx * 1.14;
            cellAspect = cellW / cellH;
            cols = Math.floor(width / cellW);
            rows = Math.floor(height / cellH);

            // Deterministic scatter of math glyphs so every monitor gets the same field.
            var alphabet = "∫Σπ∞∂√λθφζΔ≈≠≤≥×÷±·";
            var seed = 1337;
            function rand() {
                seed = (seed * 1664525 + 1013904223) >>> 0;
                return seed / 4294967296;
            }
            var count = Math.max(16, Math.round(cols * rows / 85));
            var list = [];
            for (var i = 0; i < count; i++) {
                list.push({
                    col: rand() * cols,
                    row0: rand() * (rows + 6),
                    speed: 0.18 + rand() * 0.55,
                    drift: (rand() - 0.5) * 0.3,
                    phase: rand() * Math.PI * 2,
                    twinkle: 0.35 + rand() * 0.8,
                    glyph: alphabet[Math.floor(rand() * alphabet.length)],
                    alpha: 0.09 + rand() * 0.15
                });
            }
            glyphs = list;
            if (uCos.length === 0)
                buildTorusTables();
            requestPaint();
        }

        onWidthChanged: rebuild()
        onHeightChanged: rebuild()
        Component.onCompleted: rebuild()

        Timer {
            interval: 90
            repeat: true
            running: root.animate && canvas.visible && canvas.width > 0 && canvas.height > 0
            triggeredOnStart: true
            onTriggered: {
                canvas.t += interval / 1000;
                canvas.requestPaint();
            }
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (cols <= 0 || rows <= 0)
                return;

            var t = canvas.t;
            var cw = cellW;
            var ch = cellH;
            ctx.textBaseline = "middle";
            ctx.textAlign = "left";

            // 1. Sparse, slowly drifting math glyphs.
            ctx.font = fontPx + "px \"Departure Mono\"";
            for (var g = 0; g < glyphs.length; g++) {
                var item = glyphs[g];
                var gy = (item.row0 + t * item.speed) % (rows + 4) - 2;
                var gx = (item.col + t * item.drift + cols) % cols;
                var a = item.alpha * (0.55 + 0.45 * Math.sin(t * item.twinkle + item.phase));
                ctx.fillStyle = "rgba(255,255,255," + a.toFixed(3) + ")";
                ctx.fillText(item.glyph, gx * cw, (gy + 0.5) * ch);
            }

            // 2. Rotating ASCII torus, z-buffered into the character grid.
            var D = 4.2;         // camera distance
            var R = 1.0;         // major radius
            var r = 0.46;        // minor/tube radius
            var ay = t * 0.34;   // spin around vertical axis
            var ax = 0.52 + 0.20 * Math.sin(t * 0.19); // gentle nod
            var cosAy = Math.cos(ay), sinAy = Math.sin(ay);
            var cosAx = Math.cos(ax), sinAx = Math.sin(ax);

            var projMax = (R + r) / (D - (R + r));
            var scale = Math.min(cols * 0.205 / projMax,
                                 rows * 0.315 / (projMax * cellAspect));
            var cc = cols * 0.5;
            var cr = rows * 0.47;

            var total = cols * rows;
            var zbuf = new Float32Array(total);
            var shadeBuf = new Uint8Array(total);
            for (var z = 0; z < total; z++)
                zbuf[z] = 1e9;

            var lx = -0.45, ly = -0.55, lz = -0.70;
            var nu = uCos.length;
            var nv = vCos.length;
            var shadeMax = shadeChars.length - 1;

            for (var i = 0; i < nu; i++) {
                var cu = uCos[i], su = uSin[i];
                for (var j = 0; j < nv; j++) {
                    var cv = vCos[j], sv = vSin[j];
                    var rr = R + r * cv;
                    var x = rr * cu;
                    var y = rr * su;
                    var zz = r * sv;

                    var x1 = x * cosAy + zz * sinAy;
                    var z1 = -x * sinAy + zz * cosAy;
                    var y2 = y * cosAx - z1 * sinAx;
                    var z2 = y * sinAx + z1 * cosAx;

                    var nx = cv * cu;
                    var ny = cv * su;
                    var nz = sv;
                    var nx1 = nx * cosAy + nz * sinAy;
                    var nz1 = -nx * sinAy + nz * cosAy;
                    var ny2 = ny * cosAx - nz1 * sinAx;
                    var nz2 = ny * sinAx + nz1 * cosAx;

                    var ooz = 1 / (D + z2);
                    var col = Math.round(cc + x1 * ooz * scale);
                    var row = Math.round(cr + y2 * ooz * scale * cellAspect);
                    if (col < 0 || col >= cols || row < 0 || row >= rows)
                        continue;
                    var idx = row * cols + col;
                    if (z2 >= zbuf[idx])
                        continue;
                    zbuf[idx] = z2;

                    var lum = nx1 * lx + ny2 * ly + nz2 * lz;
                    if (lum < 0)
                        lum = 0;
                    lum = 0.12 + 0.88 * lum;
                    var si = 1 + Math.floor(lum * shadeMax);
                    if (si > shadeMax)
                        si = shadeMax;
                    shadeBuf[idx] = si;
                }
            }

            var styles = [];
            for (var s = 0; s <= shadeMax; s++) {
                var opacity = 0.24 + 0.58 * (s / shadeMax);
                styles[s] = "rgba(255,255,255," + opacity.toFixed(3) + ")";
            }
            for (var ri = 0; ri < rows; ri++) {
                var base = ri * cols;
                for (var ci = 0; ci < cols; ci++) {
                    var sii = shadeBuf[base + ci];
                    if (sii === 0)
                        continue;
                    ctx.fillStyle = styles[sii];
                    ctx.fillText(shadeChars[sii], ci * cw, (ri + 0.5) * ch);
                }
            }

            // 3. ASCII formula ticker at the bottom, fading between formulas.
            var period = 11;
            var fi = Math.floor(t / period) % formulas.length;
            var phase = (t / period) % 1;
            var fade = Math.min(1, phase / 0.12, (1 - phase) / 0.16);
            if (fade > 0) {
                ctx.font = formulaPx + "px \"Departure Mono\"";
                ctx.textAlign = "center";
                ctx.fillStyle = "rgba(255,255,255," + (0.55 * fade).toFixed(3) + ")";
                ctx.fillText(formulas[fi], width * 0.5, height - formulaPx * 2.2);
                ctx.textAlign = "left";
            }
        }
    }
}

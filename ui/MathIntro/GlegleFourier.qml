// Complex Fourier transform screensaver of Glegle.
// Every contour of the Glegle line art is stored as complex Fourier
// coefficients c_k. The screensaver grows the reconstruction from its lowest
// harmonics to the full drawing, while a chain of rotating epicycles traces
// the outer contour in the complex plane.

import QtQuick
import "glegleFourierData.js" as Glegle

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
        property real startWall: 0
        property bool ready: false
        property var loops: []
        property var glyphs: []
        property real ui: 1
        property real imageScale: 4
        property real originX: 0
        property real originY: 0
        property int totalTerms: 0
        property real revealEnd: 8.5
        property real fadeOut: 1.7
        property real cycleLen: 26.0

        readonly property var formulas: [
            "F(w) = int f(t) exp(-i w t) dt",
            "c_k = (1/T) int_0^T gamma(t) exp(-i 2 pi k t) dt",
            "gamma(t) = sum_{k=-inf}^{inf} c_k exp(i 2 pi k t)",
            "f(x,y) = int int F(u,v) exp(i 2 pi (ux + vy)) du dv",
            "|c_k| = sqrt(Re(c_k)^2 + Im(c_k)^2)",
            "e^(i pi) + 1 = 0"
        ]

        function buildLoops() {
            var built = [];
            var total = 0;
            for (var li = 0; li < Glegle.loops.length; li++) {
                var src = Glegle.loops[li];
                var terms = src.terms;
                var kk = [], re = [], im = [], amp = [];
                for (var j = 0; j < terms.length; j++) {
                    var k = terms[j][0], r = terms[j][1], i = terms[j][2];
                    kk.push(k);
                    re.push(r);
                    im.push(i);
                    amp.push(Math.sqrt(r * r + i * i));
                }
                var n = src.n;
                var stepC = [], stepS = [];
                for (j = 0; j < terms.length; j++) {
                    var ang = 2 * Math.PI * kk[j] / n;
                    stepC.push(Math.cos(ang));
                    stepS.push(Math.sin(ang));
                }
                var curR = new Float32Array(n);
                var curI = new Float32Array(n);
                built.push({
                    weight: src.weight,
                    n: n,
                    count: terms.length,
                    k: kk,
                    re: re,
                    im: im,
                    amp: amp,
                    stepC: stepC,
                    stepS: stepS,
                    curR: curR,
                    curI: curI,
                    curActive: 0
                });
                total += terms.length;
            }
            loops = built;
            totalTerms = total;

            // Deterministic slow field of drifting Fourier/math glyphs.
            var alphabet = "∫Σπ∞∂√λθφζΔ≈≠≤≥×÷±·";
            var seed = 424242;
            function rand() {
                seed = (seed * 1664525 + 1013904223) >>> 0;
                return seed / 4294967296;
            }
            var list = [];
            var gw = Math.max(1, Math.floor(width / (24 * ui)));
            var gh = Math.max(1, Math.floor(height / (34 * ui)));
            var count = Math.max(18, Math.round(gw * gh / 18));
            for (var gi = 0; gi < count; gi++) {
                list.push({
                    x: rand() * width,
                    y0: rand() * height,
                    drift: (rand() - 0.5) * 14,
                    speed: 3 + rand() * 10,
                    phase: rand() * Math.PI * 2,
                    twinkle: 0.3 + rand() * 0.7,
                    glyph: alphabet[Math.floor(rand() * alphabet.length)],
                    alpha: 0.05 + rand() * 0.09,
                    size: (0.8 + rand() * 0.7)
                });
            }
            glyphs = list;
        }

        function rebuild() {
            if (width <= 0 || height <= 0)
                return;
            ui = Math.max(0.7, Math.min(1.5, Math.min(width, height) / 1440));
            originX = width * 0.5;
            originY = height * 0.47;
            var drawSize = Math.min(width * 0.80, height * 0.70);
            imageScale = drawSize / Glegle.imageSize;

            var gw = Math.max(1, Math.floor(width / (24 * ui)));
            var gh = Math.max(1, Math.floor(height / (34 * ui)));
            buildLoops();
            ready = true;
            requestPaint();
        }

        // Add newly included harmonics to a contour's running partial sum.
        // During the reveal the active count only grows, so each coefficient
        // is evaluated once instead of once per frame.
        function updateLoopProgress(loop, active) {
            var n = loop.n;
            var i, j;
            if (active < loop.curActive) {
                for (i = 0; i < n; i++) {
                    loop.curR[i] = 0;
                    loop.curI[i] = 0;
                }
                loop.curActive = 0;
            }
            if (active > loop.curActive) {
                for (j = loop.curActive; j < active; j++) {
                    var a = loop.re[j], b = loop.im[j];
                    var c = loop.stepC[j], s = loop.stepS[j];
                    var rr = a, ri = b;
                    for (i = 0; i < n; i++) {
                        loop.curR[i] += rr;
                        loop.curI[i] += ri;
                        var nr = rr * c - ri * s;
                        ri = rr * s + ri * c;
                        rr = nr;
                    }
                }
                loop.curActive = active;
            }
        }

        function smoothstep(x) {
            if (x <= 0)
                return 0;
            if (x >= 1)
                return 1;
            return x * x * (3 - 2 * x);
        }

        onWidthChanged: rebuild()
        onHeightChanged: rebuild()
        Component.onCompleted: rebuild()

        Timer {
            interval: 33
            repeat: true
            running: root.animate && canvas.visible && canvas.width > 0 && canvas.height > 0
            triggeredOnStart: true
            onRunningChanged: {
                if (!running)
                    canvas.startWall = 0;
            }
            onTriggered: {
                var now = Date.now();
                if (canvas.startWall <= 0)
                    canvas.startWall = now;
                canvas.t = (now - canvas.startWall) / 1000;
                canvas.requestPaint();
            }
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (!ready)
                return;
            renderFrame(ctx);
        }

        function renderFrame(ctx) {
            var W = width, H = height, u = ui;

            var ct = t % cycleLen;
            var fadeIn = smoothstep(Math.min(1, ct / 0.7));
            var fadeOutK = ct > cycleLen - fadeOut
                    ? 1 - smoothstep((ct - (cycleLen - fadeOut)) / fadeOut)
                    : 1;
            var globalFade = fadeIn * fadeOutK;
            var p = ct < revealEnd ? smoothstep(ct / revealEnd) : 1.0;

            // ---------- faint background glyph field ----------
            var glyphPx = Math.max(18, Math.round(32 * u));
            ctx.font = glyphPx + "px \"Departure Mono\"";
            ctx.textBaseline = "middle";
            ctx.textAlign = "left";
            for (var g = 0; g < glyphs.length; g++) {
                var item = glyphs[g];
                var gy = (item.y0 + t * item.speed) % (H + 60) - 30;
                var gx = (item.x + Math.sin(t * 0.11 + item.phase) * 26 * u + W) % W;
                var ga = item.alpha * (0.55 + 0.45 * Math.sin(t * item.twinkle + item.phase));
                ctx.fillStyle = "rgba(255,255,255," + (ga * globalFade).toFixed(3) + ")";
                ctx.font = Math.round(glyphPx * item.size) + "px \"Departure Mono\"";
                ctx.fillText(item.glyph, gx, gy);
            }

            // ---------- HUD: blueprint grid and axes ----------
            var gridStep = Math.round(48 * u);
            if (gridStep > 0) {
                ctx.lineWidth = 1;
                ctx.strokeStyle = "rgba(255,255,255," + (0.055 * globalFade).toFixed(3) + ")";
                ctx.beginPath();
                for (var xg = (originX % gridStep); xg < W; xg += gridStep) {
                    ctx.moveTo(Math.round(xg) + 0.5, 0);
                    ctx.lineTo(Math.round(xg) + 0.5, H);
                }
                for (var yg = (originY % gridStep); yg < H; yg += gridStep) {
                    ctx.moveTo(0, Math.round(yg) + 0.5);
                    ctx.lineTo(W, Math.round(yg) + 0.5);
                }
                ctx.stroke();

                // Complex-plane axes through the centre of Glegle.
                ctx.strokeStyle = "rgba(255,255,255," + (0.13 * globalFade).toFixed(3) + ")";
                ctx.beginPath();
                ctx.moveTo(originX - 150 * imageScale * 0.72, originY);
                ctx.lineTo(originX + 150 * imageScale * 0.72, originY);
                ctx.moveTo(originX, originY - 150 * imageScale * 0.72);
                ctx.lineTo(originX, originY + 150 * imageScale * 0.72);
                ctx.stroke();

                // Pixel corner brackets around the drawing area.
                var half = 128 * imageScale;
                var len = 22 * u;
                var bx0 = originX - half, bx1 = originX + half;
                var by0 = originY - half, by1 = originY + half;
                ctx.strokeStyle = "rgba(255,255,255," + (0.34 * globalFade).toFixed(3) + ")";
                ctx.lineWidth = Math.max(1, 1.5 * u);
                ctx.beginPath();
                // top-left
                ctx.moveTo(bx0, by0 + len); ctx.lineTo(bx0, by0); ctx.lineTo(bx0 + len, by0);
                // top-right
                ctx.moveTo(bx1 - len, by0); ctx.lineTo(bx1, by0); ctx.lineTo(bx1, by0 + len);
                // bottom-left
                ctx.moveTo(bx0, by1 - len); ctx.lineTo(bx0, by1); ctx.lineTo(bx0 + len, by1);
                // bottom-right
                ctx.moveTo(bx1 - len, by1); ctx.lineTo(bx1, by1); ctx.lineTo(bx1, by1 - len);
                ctx.stroke();
            }

            // ---------- Fourier curves of all Glegle contours ----------
            var activeTotal = 0;
            var mainActive = 0;
            if (globalFade > 0.002 && p > 0) {
                ctx.lineJoin = "round";
                ctx.lineCap = "round";
                ctx.lineWidth = Math.max(1.4, imageScale * 0.78);
                for (var li = 0; li < loops.length; li++) {
                    var loop = loops[li];
                    var active = Math.max(2, Math.min(loop.count, Math.ceil(p * loop.count)));
                    if (li === 0)
                        mainActive = active;
                    activeTotal += active;
                    updateLoopProgress(loop, active);
                    var rr = loop.curR;
                    var ri = loop.curI;
                    var alpha = (li === 0 ? 0.96 : 0.86) * globalFade;
                    ctx.strokeStyle = "rgba(255,255,255," + alpha.toFixed(3) + ")";
                    ctx.beginPath();
                    for (var i = 0; i < loop.n; i++) {
                        var sx = originX + rr[i] * imageScale;
                        var sy = originY + ri[i] * imageScale;
                        if (i === 0)
                            ctx.moveTo(sx, sy);
                        else
                            ctx.lineTo(sx, sy);
                    }
                    ctx.closePath();
                    ctx.stroke();
                }
            } else {
                activeTotal = 0;
                mainActive = 0;
            }
            if (p >= 1) {
                // during the hold phase every loop is complete
                activeTotal = totalTerms;
                mainActive = loops.length > 0 ? loops[0].count : 0;
            }

            // ---------- Rotating epicycle chain (outer contour) ----------
            if (loops.length > 0 && globalFade > 0.002 && mainActive > 1) {
                var ml = loops[0];
                var tau = (t * 0.085) % 1;
                // Constant term is the centre of this contour in the complex plane.
                var cx = 0, cy = 0;
                var k0 = -1;
                for (var z = 0; z < ml.count; z++) {
                    if (ml.k[z] === 0) {
                        k0 = z;
                        break;
                    }
                }
                if (k0 >= 0) {
                    cx = ml.re[k0];
                    cy = ml.im[k0];
                }
                var px = originX + cx * imageScale;
                var py = originY + cy * imageScale;
                var circles = [];
                var arms = [];
                for (var ej = 0; ej < mainActive; ej++) {
                    var kk = ml.k[ej];
                    if (kk === 0)
                        continue;
                    var ang = 2 * Math.PI * kk * tau;
                    var ca = Math.cos(ang), sa = Math.sin(ang);
                    var vr = ml.re[ej] * ca - ml.im[ej] * sa;
                    var vi = ml.re[ej] * sa + ml.im[ej] * ca;
                    var nx = px + vr * imageScale;
                    var ny = py + vi * imageScale;
                    var rad = ml.amp[ej] * imageScale;
                    if (ej < 22 && rad > 2.0 * u)
                        circles.push([px, py, rad]);
                    if (rad > 0.9 * u)
                        arms.push([px, py, nx, ny]);
                    px = nx;
                    py = ny;
                }

                // Faint circles of the epicycles.
                ctx.lineWidth = Math.max(1, 1.05 * u);
                ctx.strokeStyle = "rgba(255,255,255," + (0.16 * globalFade).toFixed(3) + ")";
                ctx.beginPath();
                for (var ci = 0; ci < circles.length; ci++) {
                    var cc = circles[ci];
                    ctx.moveTo(cc[0] + cc[2], cc[1]);
                    ctx.arc(cc[0], cc[1], cc[2], 0, Math.PI * 2);
                }
                ctx.stroke();

                // Arms from centre to centre.
                ctx.strokeStyle = "rgba(255,255,255," + (0.36 * globalFade).toFixed(3) + ")";
                ctx.beginPath();
                for (var ai = 0; ai < arms.length; ai++) {
                    var aa = arms[ai];
                    ctx.moveTo(aa[0], aa[1]);
                    ctx.lineTo(aa[2], aa[3]);
                }
                ctx.stroke();

                // Tip of the final phasor.
                ctx.fillStyle = "rgba(255,255,255," + (0.95 * globalFade).toFixed(3) + ")";
                ctx.beginPath();
                ctx.arc(px, py, Math.max(2, 3.2 * u), 0, Math.PI * 2);
                ctx.fill();

                // A tiny crosshair at the centre of the complex plane.
                ctx.strokeStyle = "rgba(255,255,255," + (0.26 * globalFade).toFixed(3) + ")";
                ctx.lineWidth = 1;
                ctx.beginPath();
                ctx.moveTo(originX - 6 * u, originY);
                ctx.lineTo(originX + 6 * u, originY);
                ctx.moveTo(originX, originY - 6 * u);
                ctx.lineTo(originX, originY + 6 * u);
                ctx.stroke();
            }

            // ---------- HUD text ----------
            var margin = Math.round(54 * u);
            var titlePx = Math.max(18, Math.round(30 * u));
            var midPx = Math.max(13, Math.round(18 * u));
            var smallPx = Math.max(11, Math.round(14 * u));

            ctx.textAlign = "left";
            ctx.textBaseline = "alphabetic";
            ctx.fillStyle = "rgba(255,255,255," + (0.94 * globalFade).toFixed(3) + ")";
            ctx.font = "bold " + titlePx + "px \"Departure Mono\"";
            ctx.fillText("[ FOURIER TRANSFORM // GLEGLE ]", margin, margin + titlePx);

            ctx.fillStyle = "rgba(255,255,255," + (0.68 * globalFade).toFixed(3) + ")";
            ctx.font = midPx + "px \"Departure Mono\"";
            ctx.fillText("gamma(t) = sum_{k} c_k exp(i 2 pi k t)", margin, margin + titlePx + midPx * 1.65);
            ctx.fillText("c_k = (1/T) int_0^T gamma(t) exp(-i 2 pi k t) dt", margin, margin + titlePx + midPx * 3.15);

            ctx.fillStyle = "rgba(255,255,255," + (0.46 * globalFade).toFixed(3) + ")";
            ctx.font = smallPx + "px \"Departure Mono\"";
            ctx.fillText("CONTOURS " + loops.length + "  //  COMPLEX COEFFICIENTS " + totalTerms, margin, margin + titlePx + midPx * 3.15 + smallPx * 1.8);

            ctx.textAlign = "right";
            ctx.fillStyle = "rgba(255,255,255," + (0.86 * globalFade).toFixed(3) + ")";
            ctx.font = midPx + "px \"Departure Mono\"";
            ctx.fillText("PHASORS " + String(activeTotal).padStart(3, " ") + " / " + totalTerms, W - margin, margin + midPx);
            ctx.fillStyle = "rgba(255,255,255," + (0.5 * globalFade).toFixed(3) + ")";
            ctx.font = smallPx + "px \"Departure Mono\"";
            ctx.fillText("t = " + ct.toFixed(2).padStart(5, " ") + " s  //  cycle " + cycleLen.toFixed(0) + " s", W - margin, margin + midPx + smallPx * 1.9);
            ctx.fillText("gamma : R/Z -> C   (Glegle, 250 x 250)", W - margin, margin + midPx + smallPx * 3.8);

            // ---------- Harmonic magnitude spectrum (bottom-left) ----------
            if (loops.length > 0 && globalFade > 0.002) {
                var spec = loops[0];
                var bars = Math.min(44, spec.count);
                var barW = Math.max(2, Math.round(4 * u));
                var gap = Math.max(1, Math.round(2 * u));
                var specX = margin;
                var baseY = H - Math.round(136 * u);
                var specH = Math.round(76 * u);
                var maxAmp = spec.amp[0] || 1;
                ctx.fillStyle = "rgba(255,255,255," + (0.52 * globalFade).toFixed(3) + ")";
                ctx.font = smallPx + "px \"Departure Mono\"";
                ctx.textAlign = "left";
                ctx.textBaseline = "alphabetic";
                ctx.fillText("|c_k|  //  GLEGLE HARMONICS", specX, baseY + specH + smallPx * 1.9);
                ctx.fillStyle = "rgba(255,255,255," + (0.26 * globalFade).toFixed(3) + ")";
                ctx.fillRect(specX, baseY + 0.5, bars * (barW + gap), 1);
                for (var bi = 0; bi < bars; bi++) {
                    var bh = Math.max(1, Math.round(specH * Math.sqrt(spec.amp[bi] / maxAmp)));
                    // During the reveal, light up only the harmonics already included.
                    var included = bi < mainActive || p >= 1;
                    ctx.fillStyle = "rgba(255,255,255," + ((included ? 0.82 : 0.2) * globalFade).toFixed(3) + ")";
                    ctx.fillRect(specX + bi * (barW + gap), baseY + specH - bh, barW, bh);
                }
            }

            // ---------- Formula ticker (bottom centre) ----------
            var period = 11;
            var fi = Math.floor(t / period) % formulas.length;
            var ph = (t / period) % 1;
            var fade = Math.min(1, ph / 0.12, (1 - ph) / 0.16);
            if (fade > 0) {
                var formulaPx = Math.max(14, Math.round(20 * u));
                ctx.font = formulaPx + "px \"Departure Mono\"";
                ctx.textAlign = "center";
                ctx.textBaseline = "alphabetic";
                ctx.fillStyle = "rgba(255,255,255," + (0.66 * fade * globalFade).toFixed(3) + ")";
                ctx.fillText(formulas[fi], W * 0.5, H - Math.round(44 * u));
            }
        }
    }
}

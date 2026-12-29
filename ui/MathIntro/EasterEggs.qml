import QtQuick

// Rare maths visitors between the starfield and the cards.
Item {
    id: root

    required property MathBackdrop backdrop
    property real clock: 0
    property int px: 2
    property alias moon: moon
    property string egg: ""
    property real started: 0
    property real nextAt: 25
    property real laneX: 0.4
    property real laneY: 0.3
    readonly property real t: egg ? clock - started : 0
    readonly property var durations: ({ pi: width / px / 70 + 1, zeno: 17, euler: 18, pascal: 14, fibonacci: 13, fourier: 12 })
    readonly property var rainbow: ["#ffffff", "#d0d0d0", "#b0b0b0", "#909090", "#e0e0e0", "#c0c0c0"]

    function launch(name) {
        if (!(name in durations))
            return;
        laneX = 0.15 + Math.random() * 0.4;
        laneY = 0.12 + Math.random() * 0.3;
        started = clock;
        egg = name;
    }

    function snap(v) {
        return Math.round(v / px) * px;
    }

    onClockChanged: {
        if (egg && t > durations[egg]) {
            egg = "";
            nextAt = clock + 50 + Math.random() * 100;
        } else if (!egg && clock > nextAt) {
            const names = Object.keys(durations);
            launch(names[Math.floor(Math.random() * names.length)]);
        }
    }

    // Pi o'clock: 3:14 and 15:14.
    Timer {
        property string last: ""
        interval: 20000
        repeat: true
        running: true
        onTriggered: {
            const now = Qt.formatTime(new Date(), "HH:mm");
            if (now !== last && (now === "03:14" || now === "15:14"))
                root.launch("pi");
            last = now;
        }
    }

    component Sprite: Image {
        property int zoom: 3
        width: implicitWidth * root.px * zoom
        height: implicitHeight * root.px * zoom
        smooth: false
    }

    component Label: Text {
        font.family: "Departure Mono"
        font.pixelSize: root.px * 11
        color: "#f2f2f2"
        style: Text.Outline
        styleColor: "#000000"
    }

    component Dot: Rectangle {
        width: root.px * 3
        height: width
    }

    Sprite {
        id: moon

        readonly property var lines: ["Sei ε < 0.", "trivial.", "Beweis: Übung.", "0,999... = 1", "57 ist prim.", "1729 = 1³ + 12³ = 9³ + 10³", "e^(iπ) + 1 = 0", "o.B.d.A. ist heute Freitag."]

        function speak() {
            bubble.line = (bubble.line + 1) % lines.length;
            hush.restart();
        }

        zoom: 2
        x: root.snap(root.width * 0.86 - width / 2)
        y: root.px * 40
        source: "eggs/moon.png"
        opacity: 0.85
    }

    Rectangle {
        id: bubble

        property int line: -1

        parent: root.parent
        z: 15
        visible: hush.running
        x: moon.x - width - root.px * 6
        y: moon.y + root.px * 30
        width: words.width + root.px * 16
        height: words.height + root.px * 10
        color: "#f2f2f2"
        border.width: root.px * 2
        border.color: "#000000"

        Text {
            id: words
            anchors.centerIn: parent
            font.family: "Departure Mono"
            font.pixelSize: root.px * 11
            color: "#000000"
            text: moon.lines[bubble.line] ?? ""
        }
        Timer { id: hush; interval: 3500 }
    }

    // Munches the digits of pi.
    Item {
        id: pi

        readonly property string digits: "3.14159265358979323846264338327950288419716939937510582097494459"
        readonly property real front: root.t * root.px * 70 - mouth.width

        visible: root.egg === "pi"
        y: root.snap(root.height * (root.laneY + 0.2))

        Repeater {
            model: pi.visible ? Math.min(pi.digits.length, Math.ceil(root.width / (root.px * 24))) : 0

            Label {
                required property int index
                x: index * root.px * 24 + root.px * 8
                y: (mouth.height - height) / 2
                visible: x > pi.front + mouth.width * 0.6
                font.pixelSize: root.px * 22
                color: "#c8c8c8"
                text: pi.digits[index]
            }
        }
        Sprite {
            id: mouth
            x: root.snap(pi.front)
            source: "eggs/muncher" + Math.floor(root.t * 5) % 2 + ".png"
        }
    }

    // Achilles halves his distance to the tortoise again and again. The series converges, so he catches it.
    Item {
        id: zeno

        readonly property real steps: root.t / 1.6
        readonly property bool caught: steps > 7
        readonly property real goal: root.width * 0.7
        readonly property real gap: root.width * 0.55

        function place(s) {
            return caught ? 0 : -gap * Math.pow(2, -s);
        }

        visible: root.egg === "zeno"

        Sprite {
            id: achilles
            x: root.snap(zeno.goal + zeno.place(zeno.steps) - width)
            y: root.height - root.backdrop.ground(x + width / 2) - height
            source: "eggs/achilles" + (zeno.caught ? 1 : Math.floor(root.t * 5) % 2) + ".png"
        }
        Sprite {
            x: root.snap(zeno.goal + zeno.place(zeno.steps + 1))
            y: root.height - root.backdrop.ground(x + width / 2) - height
            source: "eggs/tortoise.png"
        }
        Label {
            x: root.snap(zeno.goal - width / 2)
            y: root.height - root.px * 130
            color: zeno.caught ? "#ffffff" : "#f2f2f2"
            text: {
                const terms = [];
                for (let k = 1; k <= Math.min(5, Math.floor(zeno.steps) + 1); k++)
                    terms.push("1/" + Math.pow(2, k));
                return terms.join(" + ") + (zeno.steps > 5 ? " + ..." : "") + (zeno.caught ? " = 1" : "");
            }
        }
    }

    // A point on the unit circle draws the sine.
    Item {
        id: euler

        readonly property real radius: root.px * 46
        readonly property real angle: Math.min(root.t * 0.75, 3 * Math.PI)

        visible: root.egg === "euler"
        x: root.snap(root.width * root.laneX)
        y: root.snap(root.height * root.laneY + radius)

        Repeater {
            model: euler.visible ? 48 : 0

            Dot {
                required property int index
                x: root.snap(Math.cos(index * Math.PI / 24) * euler.radius)
                y: root.snap(Math.sin(index * Math.PI / 24) * euler.radius)
                color: "#a8a8a8"
            }
        }
        Repeater {
            model: euler.visible ? 12 : 0

            Dot {
                required property int index
                x: root.snap(Math.cos(euler.angle) * euler.radius * index / 11)
                y: root.snap(-Math.sin(euler.angle) * euler.radius * index / 11)
                color: "#ffffff"
            }
        }
        Repeater {
            model: euler.visible ? 95 : 0

            Dot {
                required property int index
                visible: index * 0.1 <= euler.angle
                x: euler.radius + root.px * (16 + index * 3)
                y: root.snap(-Math.sin(index * 0.1) * euler.radius)
                color: "#b0b0b0"
            }
        }
        Label {
            x: -width / 2
            y: euler.radius + root.px * 10
            text: euler.angle >= 3 * Math.PI ? "e^(iπ) + 1 = 0" : "e^(it) = cos t + i sin t"
            color: euler.angle >= 3 * Math.PI ? "#ffffff" : "#f2f2f2"
        }
    }

    // The odd numbers in Pascal's triangle form the Sierpinski triangle.
    Item {
        id: pascal

        readonly property int cell: root.px * 5
        readonly property var odd: {
            const list = [];
            for (let n = 0; n < 32; n++)
                for (let k = 0; k <= n; k++)
                    if ((n & k) === k)
                        list.push([n, k]);
            return list;
        }

        visible: root.egg === "pascal"
        x: root.snap(root.width * root.laneX) + 16 * cell
        y: root.snap(root.height * root.laneY)

        Repeater {
            model: pascal.visible ? pascal.odd.length : 0

            Rectangle {
                required property int index
                readonly property int n: pascal.odd[index][0]

                visible: n < root.t * 5
                x: root.snap((pascal.odd[index][1] - n / 2) * pascal.cell)
                y: n * pascal.cell
                width: pascal.cell - root.px
                height: width
                color: root.rainbow[Math.floor(n / 6) % 6]
            }
        }
        Label {
            visible: root.t > 6.5
            x: -width / 2
            y: 32 * pascal.cell + root.px * 6
            text: "Pascal mod 2 = Sierpinski"
        }
    }

    // Fibonacci squares, each one attached to the longer side of the rectangle so far.
    Item {
        id: fibonacci

        readonly property int cell: root.px * 7
        readonly property var squares: {
            let [left, top, right, bottom] = [0, 0, 1, 1];
            const list = [[0, 0, 1]];
            for (let i = 0; i < 7; i++) {
                const size = i % 2 ? right - left : bottom - top;
                if (i % 4 === 0) {
                    list.push([right, top, size]);
                    right += size;
                } else if (i % 4 === 1) {
                    list.push([left, top - size, size]);
                    top -= size;
                } else if (i % 4 === 2) {
                    list.push([left - size, top, size]);
                    left -= size;
                } else {
                    list.push([left, bottom, size]);
                    bottom += size;
                }
            }
            return list.map(s => [s[0] - left, s[1] - top, s[2]]);
        }

        visible: root.egg === "fibonacci"
        x: root.snap(root.width * root.laneX)
        y: root.snap(root.height * root.laneY)

        Repeater {
            model: fibonacci.visible ? 8 : 0

            Rectangle {
                id: square

                required property int index
                readonly property var spot: fibonacci.squares[index]

                visible: root.t > index * 0.9
                x: spot[0] * fibonacci.cell
                y: spot[1] * fibonacci.cell
                width: spot[2] * fibonacci.cell
                height: width
                color: Qt.alpha(border.color, 0.3)
                border.width: root.px * 2
                border.color: root.rainbow[index % 6]

                Label {
                    anchors.centerIn: parent
                    visible: square.spot[2] > 1
                    text: square.spot[2]
                }
            }
        }
        Label {
            visible: root.t > 8
            y: 21 * fibonacci.cell + root.px * 6
            text: "34/21 = 1,619...  →  φ"
        }
    }

    // Fourier sums closing in on a square wave. Reward for a x5 combo.
    Item {
        id: fourier

        readonly property int step: root.px * 8

        visible: root.egg === "fourier"
        y: root.snap(root.height * 0.45)

        Repeater {
            model: fourier.visible ? 6 : 0

            Item {
                id: wave

                required property int index

                Repeater {
                    model: Math.ceil(root.width / fourier.step)

                    Rectangle {
                        required property int index
                        readonly property real level: {
                            const angle = index * fourier.step / root.width * 6 * Math.PI;
                            let sum = 0;
                            for (let k = 1; k <= 2 * wave.index + 1; k += 2)
                                sum += Math.sin(k * angle) / k;
                            return sum;
                        }

                        visible: x < (root.t - wave.index * 0.8) * root.width / 4
                        x: index * fourier.step
                        y: root.snap(-level * root.px * 80)
                        width: fourier.step
                        height: root.px * 3
                        color: root.rainbow[wave.index]
                    }
                }
            }
        }
        Label {
            x: (root.width - width) / 2
            y: root.px * 40 - fourier.y
            font.pixelSize: root.px * 22
            color: "#ffffff"
            text: "sin x + sin(3x)/3 + sin(5x)/5 + ..."
        }
    }
}

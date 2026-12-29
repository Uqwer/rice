import QtQuick

// Monochrome ASCII math field, drawn small and enlarged without smoothing.
Item {
    id: root

    property real clock: 0
    property int px: 2
    property bool landscape: false
    readonly property int cell: px * 2
    readonly property var palette: ["#ffffff", "#d0d0d0", "#a8a8a8", "#8a8a8a", "#e0e0e0", "#bdbdbd", "#9e9e9e", "#c8c8c8"]

    readonly property int ridgeStep: px * 8
    readonly property var ridges: [
        { tone: "#242424", base: 0.20, amp: 0.05, freq: 5, pace: 0.10 },
        { tone: "#151515", base: 0.12, amp: 0.045, freq: 8, pace: 0.22 },
        { tone: "#0a0a0a", base: 0.055, amp: 0.03, freq: 13, pace: 0.45 }
    ]

    function ridgeHeight(ridge, column) {
        const t = column * ridgeStep / width * ridge.freq + clock * ridge.pace;
        const level = ridge.base + ridge.amp * (Math.sin(t) + 0.5 * Math.sin(2.3 * t + 1));
        return Math.round(level * height / ridgeStep) * ridgeStep;
    }

    // Height of the front ridge at x.
    function ground(x) {
        return ridgeHeight(ridges[2], Math.floor(x / ridgeStep));
    }

    function hash(n) {
        const v = Math.sin(n * 127.1 + 311.7) * 43758.5453;
        return v - Math.floor(v);
    }

    layer.enabled: true
    layer.smooth: false
    layer.textureSize: Qt.size(Math.ceil(width / cell), Math.ceil(height / cell))

    Repeater {
        model: ["#000000", "#020202", "#040404", "#060606", "#090909", "#0c0c0c", "#101010"]

        Rectangle {
            required property int index
            required property string modelData

            width: root.width
            height: Math.ceil(root.height / 7)
            y: index * height
            color: modelData
        }
    }

    Repeater {
        model: 110

        Rectangle {
            required property int index
            readonly property int layerNo: 1 + index % 3

            width: root.cell * (layerNo === 3 ? 2 : 1)
            height: width
            x: root.width - (root.clock * 14 * layerNo + root.hash(index) * root.width) % root.width
            y: root.hash(index + 200) * root.height
            color: index % 4 ? "#ffffff" : root.palette[index % 8]
            opacity: Math.floor(root.clock * 2 + index) % 7 ? 0.8 : 0.2
        }
    }

    Repeater {
        model: Math.ceil(root.width / (root.px * 34))

        Text {
            required property int index
            readonly property string symbols: "∀∃εδ∑∫∞→⇒∈ℝℕℂ≤≥≠∂π√∪∩ξαλ0123456789"
            readonly property real travel: root.height + height
            readonly property real pace: root.px * (16 + root.hash(index + 7) * 26)

            x: index * root.px * 34
            y: (root.clock * pace + root.hash(index) * travel) % travel - height
            font.family: "Departure Mono"
            font.bold: true
            font.pixelSize: root.px * 20
            color: root.palette[index % root.palette.length]
            opacity: 0.16 + root.hash(index + 3) * 0.2
            text: {
                const out = [];
                const count = 6 + Math.floor(root.hash(index + 11) * 12);
                for (let i = 0; i < count; i++)
                    out.push(symbols[Math.floor(root.hash(index * 97 + i) * symbols.length)]);
                return out.join("\n");
            }
        }
    }

    Repeater {
        model: root.landscape ? root.ridges : []

        Item {
            id: ridge

            required property var modelData

            Repeater {
                model: Math.ceil(root.width / root.ridgeStep)

                Rectangle {
                    required property int index

                    x: index * root.ridgeStep
                    width: root.ridgeStep
                    height: root.ridgeHeight(ridge.modelData, index)
                    y: root.height - height
                    color: ridge.modelData.tone
                }
            }
        }
    }
}

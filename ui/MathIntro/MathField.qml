import QtQuick

Item {
    id: root

    property bool busy: false
    property bool launching: false
    readonly property int cardTotal: 42
    readonly property var palette: ["#ffffff", "#d0d0d0", "#a8a8a8", "#8a8a8a", "#bdbdbd", "#e6e6e6", "#9e9e9e", "#c8c8c8"]
    readonly property int px: Math.max(1, Math.round(height / 720))
    readonly property bool wide: width >= 2200
    readonly property int rows: 5
    // The login widgets sit in the middle, so no cards live there.
    readonly property var columns: wide ? [0.107, 0.322, 0.678, 0.893] : [0.155, 0.845]
    readonly property var cells: {
        const list = [];
        for (const c of columns) {
            for (let r = 0; r < rows; r++)
                list.push({ c: c, r: r });
        }
        return list;
    }
    property var spare: []
    property real clock: 0
    property real pending: 0
    property real speed: busy || launching ? 6 : 1
    property real squeeze: busy && !launching ? 0.86 : 1
    property real burst: launching ? 1 : 0
    property real shake: 0

    clip: true

    function fail() {
        shakeAnim.restart();
    }

    function hash(n) {
        const v = Math.sin(n * 127.1 + 311.7) * 43758.5453;
        return v - Math.floor(v);
    }

    function snap(v, unit) {
        return Math.round(v / unit) * unit;
    }

    Behavior on speed { NumberAnimation { duration: 300 } }
    Behavior on squeeze { NumberAnimation { duration: 450; easing.type: Easing.OutBack } }
    Behavior on burst { NumberAnimation { duration: 900; easing.type: Easing.InCubic } }

    SequentialAnimation {
        id: shakeAnim
        PropertyAction { target: root; property: "shake"; value: 8 }
        PauseAnimation { duration: 60 }
        PropertyAction { target: root; property: "shake"; value: -8 }
        PauseAnimation { duration: 60 }
        PropertyAction { target: root; property: "shake"; value: 5 }
        PauseAnimation { duration: 60 }
        PropertyAction { target: root; property: "shake"; value: -5 }
        PauseAnimation { duration: 60 }
        PropertyAction { target: root; property: "shake"; value: 0 }
    }

    // Everything advances in 30 fps steps, like the old consoles.
    FrameAnimation {
        running: root.visible
        onTriggered: {
            root.pending += Math.min(frameTime, 0.05);
            if (root.pending < 1 / 30)
                return;
            root.clock += root.pending * root.speed;
            root.pending = 0;
        }
    }

    Component.onCompleted: {
        const extra = [];
        for (let i = cells.length; i < cardTotal; i++)
            extra.push(i);
        spare = extra;
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    MathBackdrop {
        anchors.fill: parent
        clock: root.clock
        px: root.px
        opacity: 1 - root.burst
    }

    Repeater {
        model: root.launching || root.burst > 0 ? 160 : 0

        Rectangle {
            required property int index
            readonly property real angle: root.hash(index + 60) * 6.283
            readonly property real reach: root.burst * root.width * (0.35 + root.hash(index + 90))

            width: root.px * (4 + index % 3 * 4)
            height: width
            x: root.snap(root.width / 2 + Math.cos(angle) * reach, root.px * 4)
            y: root.snap(root.height / 2 + Math.sin(angle) * reach, root.px * 4)
            color: root.palette[index % root.palette.length]
            visible: root.burst > 0.02 && root.burst < 0.98
        }
    }

    Repeater {
        id: cards
        model: root.cells

        Image {
            id: card

            required property int index
            required property var modelData
            property int face: index
            property real fade: 0
            readonly property real phase: root.hash(index + 5) * 6.283
            readonly property real cellH: root.height / root.rows
            readonly property real homeX: (modelData.c - 0.5) * root.width
            readonly property real homeY: (modelData.r + 0.5) * cellH - root.height / 2
            readonly property real driftX: Math.sin(root.clock * 0.5 + phase) * root.width * 0.008
            readonly property real driftY: Math.cos(root.clock * 0.7 + phase * 1.7) * cellH * 0.1
            readonly property real push: root.squeeze * (1 + root.burst * 4.2)

            function swap() {
                swapAnim.restart();
            }

            source: "cards/" + face + ".png"
            smooth: false
            width: implicitWidth * root.px
            height: implicitHeight * root.px
            x: root.snap(root.width / 2 + (homeX + driftX) * push - width / 2 + root.shake * root.px, root.px)
            y: root.snap(root.height / 2 + (homeY + driftY) * push - height / 2, root.px)
            scale: 1 + Math.floor(root.burst * 4) / 2
            // Blinks in and out in hard steps instead of fading smoothly.
            opacity: Math.floor(fade * 4) / 4

            NumberAnimation on fade {
                to: 1
                duration: 500 + card.index * 60
            }

            SequentialAnimation {
                id: swapAnim
                NumberAnimation { target: card; property: "fade"; to: 0; duration: 350 }
                ScriptAction {
                    script: {
                        const pool = root.spare.slice();
                        const next = pool.shift();
                        pool.push(card.face);
                        root.spare = pool;
                        card.face = next;
                    }
                }
                NumberAnimation { target: card; property: "fade"; to: 1; duration: 350 }
            }
        }
    }

    Timer {
        property int cursor: 0

        interval: 1800
        repeat: true
        running: root.visible && !root.busy && !root.launching
        onTriggered: {
            cards.itemAt(cursor)?.swap();
            cursor = (cursor + 3) % cards.count;
        }
    }
}

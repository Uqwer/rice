import QtQuick
import "pairs.js" as Pairs

// Drag a Frage onto its Antwort (or the other way round) to solve it.
Item {
    id: root

    property int score: 0
    property int solved: 0
    property int combo: 0
    property real clock: 0
    property list<Item> cardItems
    readonly property int px: Math.max(1, Math.round(height / 720))
    property bool infoSidebar: false
    readonly property real infoFraction: 0.28
    readonly property real playWidth: width * (1 - (infoSidebar ? infoFraction : 0)) - (infoSidebar ? px * 8 : 0)
    readonly property int pairCount: width >= 2200 ? 5 : 4
    readonly property int slotColumns: width >= 2200 ? 4 : 3
    readonly property int slotRows: 4
    property var deck: []
    // Cards lie face down while they are shuffled, so a new pair cannot be spotted.
    property bool shuffling: false
    property alias moon: eggs.moon

    function egg(name) {
        eggs.launch(name);
    }

    onComboChanged: if (combo === 5)
        egg("fourier")

    signal proved(int points)
    signal refuted

    function snap(v) {
        return Math.round(v / px) * px;
    }

    function shuffled(n) {
        const list = Array.from({ length: n }, (_, i) => i);
        for (let i = n - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            [list[i], list[j]] = [list[j], list[i]];
        }
        return list;
    }

    function pick() {
        const groups = [];
        for (let i = 0; i < cards.count; i++)
            groups.push(Pairs.groups[cards.get(i).pair]);
        const at = deck.findIndex(p => !groups.includes(Pairs.groups[p]));
        if (at < 0) {
            deck = shuffled(Pairs.names.length);
            return pick();
        }
        const pair = deck[at];
        deck = deck.filter(p => p !== pair);
        return pair;
    }

    function deal() {
        const pair = pick();
        cards.append({ pair: pair, proof: false });
        cards.append({ pair: pair, proof: true });
    }

    function overlap(a, b) {
        const w = Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x);
        const h = Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y);
        return w > 0 && h > 0 ? w * h : 0;
    }

    // Best partner of the opposite kind under the dragged card.
    function partnerFor(card) {
        let best = null;
        let area = 0;
        for (const other of cardItems) {
            if (!other || other === card || other.proof === card.proof)
                continue;
            const shared = overlap(card, other);
            if (shared > area && shared > 0.12 * Math.min(card.width * card.height, other.width * other.height)) {
                area = shared;
                best = other;
            }
        }
        return best;
    }

    function drop(card) {
        const other = partnerFor(card);
        if (!other)
            return;
        if (other.pair === card.pair) {
            const points = 100 * Math.min(5, combo + 1);
            const cx = (card.x + other.x + (card.width + other.width) / 2) / 2;
            const cy = (card.y + other.y + (card.height + other.height) / 2) / 2;
            effects.append({ cx: cx, cy: cy, label: Pairs.names[card.pair], points: points });
            const pair = card.pair;
            proved(points);
            Qt.callLater(() => {
                for (let i = cards.count - 1; i >= 0; i--) {
                    if (cards.get(i).pair === pair)
                        cards.remove(i);
                }
                redeal.restart();
            });
        } else {
            refuted();
            card.reject(card.x + card.width / 2 < other.x + other.width / 2 ? -1 : 1);
            other.reject(0);
        }
    }

    clip: true

    // Cards are placed relative to the screen, so wait until its size is known.
    Timer {
        interval: 150
        running: root.width > 200 && root.height > 200 && cards.count === 0
        onTriggered: redeal.triggered()
    }

    Timer {
        id: redeal
        interval: 900
        onTriggered: {
            root.shuffling = true;
            for (const card of root.cardItems)
                card.gather();
            dealOut.restart();
        }
    }

    Timer {
        id: dealOut
        interval: 420
        onTriggered: {
            while (cards.count < root.pairCount * 2)
                root.deal();
            const slots = root.shuffled(root.slotColumns * root.slotRows);
            for (let i = 0; i < root.cardItems.length; i++)
                root.cardItems[i].dealTo(slots[i]);
            faceUp.restart();
        }
    }

    Timer {
        id: faceUp
        interval: 520
        onTriggered: root.shuffling = false
    }

    // A slow tick keeps the idle desktop cheap and looks like an old console.
    Timer {
        interval: 100
        repeat: true
        running: root.visible
        onTriggered: root.clock += 0.1
    }

    ListModel { id: cards }
    ListModel { id: effects }

    MathBackdrop {
        id: backdrop
        anchors.fill: parent
        clock: root.clock
        px: root.px
        landscape: true
    }

    EasterEggs {
        id: eggs
        anchors.fill: parent
        backdrop: backdrop
        clock: root.clock
        px: root.px
    }

    Column {
        x: root.px * 14
        y: root.px * 34
        spacing: root.px * 2

        Text {
            font.family: "Departure Mono"
            font.pixelSize: root.px * 11
            color: "#ffffff"
            style: Text.Raised
            styleColor: "#000000"
            text: "SCORE " + String(root.score).padStart(6, "0") + "   q.e.d. " + root.solved
        }
        Text {
            font.family: "Departure Mono"
            font.pixelSize: root.px * 11
            color: root.combo > 1 ? "#ffffff" : "#9e9e9e"
            style: Text.Raised
            styleColor: "#000000"
            text: root.combo > 1 ? "COMBO x" + Math.min(5, root.combo) : "Frage + Antwort = q.e.d."
        }
    }

    Repeater {
        model: cards

        onItemAdded: (index, item) => root.cardItems.push(item)
        onItemRemoved: (index, item) => root.cardItems = Array.from(root.cardItems).filter(c => c && c !== item)

        Item {
            id: card

            required property int pair
            required property bool proof
            property int slot: 0
            readonly property real cellW: root.playWidth / root.slotColumns
            readonly property real cellH: (root.height - root.px * 100) / root.slotRows
            // Set by MathPads, which owns the mouse.
            property bool held: false
            property bool hovered: false
            property bool target: false
            property real bob: held ? 0 : Math.round(Math.sin(root.clock * 1.3 + slot) * 2) * root.px

            function reject(direction) {
                if (direction !== 0) {
                    const limit = root.width - width;
                    pushBack.to = root.snap(Math.max(0, Math.min(limit, x + direction * width * 0.7)));
                    pushBack.restart();
                }
                shake.restart();
            }

            width: face.implicitWidth * root.px
            height: face.implicitHeight * root.px
            z: held ? 10 : 1

            function travel(toX, toY) {
                pushBack.stop();
                moveX.to = toX;
                moveY.to = toY;
                move.restart();
            }

            function gather() {
                travel(root.snap((root.playWidth - width) / 2), root.snap((root.height - height) / 2));
            }

            function dealTo(next) {
                slot = next;
                const roomX = Math.max(0, cellW - width);
                const roomY = Math.max(0, cellH - height);
                const toX = root.snap(Math.min(root.playWidth - width, (slot % root.slotColumns) * cellW + Math.random() * roomX));
                const toY = root.snap(root.px * 50 + Math.floor(slot / root.slotColumns) * cellH + Math.random() * roomY);
                travel(toX, toY);
            }

            Component.onCompleted: {
                x = root.snap((root.playWidth - width) / 2);
                y = root.snap((root.height - height) / 2);
            }

            ParallelAnimation {
                id: move
                NumberAnimation { id: moveX; target: card; property: "x"; duration: 380; easing.type: Easing.InOutQuad }
                NumberAnimation { id: moveY; target: card; property: "y"; duration: 380; easing.type: Easing.InOutQuad }
            }

            NumberAnimation { id: pushBack; target: card; property: "x"; duration: 260; easing.type: Easing.OutBack }

            SequentialAnimation {
                id: shake
                PropertyAction { target: face; property: "x"; value: 6 * root.px }
                PauseAnimation { duration: 50 }
                PropertyAction { target: face; property: "x"; value: -6 * root.px }
                PauseAnimation { duration: 50 }
                PropertyAction { target: face; property: "x"; value: 3 * root.px }
                PauseAnimation { duration: 50 }
                PropertyAction { target: face; property: "x"; value: 0 }
            }

            Rectangle {
                x: face.x + 6 * root.px
                y: face.y + 6 * root.px + (card.held ? 4 * root.px : 0)
                width: face.width
                height: face.height
                color: "#000000"
                opacity: card.held ? 0.6 : 0
            }

            Image {
                id: face

                y: card.bob - (card.held ? 4 * root.px : 0)
                width: parent.width
                height: parent.height
                source: (card.proof ? "answers/" : "questions/") + card.pair + ".png"
                smooth: false
                // Turning over: squeeze, swap to the back, widen again.
                property bool covered: true
                transform: Scale { id: turn; origin.x: face.width / 2; xScale: 1 }

                Connections {
                    target: root
                    function onShufflingChanged() {
                        flip.restart();
                    }
                }

                SequentialAnimation {
                    id: flip
                    PropertyAction { target: turn; property: "xScale"; value: 0.5 }
                    PauseAnimation { duration: 50 }
                    PropertyAction { target: turn; property: "xScale"; value: 0.1 }
                    ScriptAction { script: face.covered = root.shuffling }
                    PauseAnimation { duration: 50 }
                    PropertyAction { target: turn; property: "xScale"; value: 0.6 }
                    PauseAnimation { duration: 50 }
                    PropertyAction { target: turn; property: "xScale"; value: 1 }
                }

                Rectangle {
                    anchors.fill: parent
                    visible: face.covered
                    color: "#141414"
                    border.width: 3 * root.px
                    border.color: "#ffffff"

                    Text {
                        anchors.centerIn: parent
                        font.family: "Departure Mono"
                        font.pixelSize: root.px * 22
                        color: "#ffffff"
                        text: "? ? ?"
                    }
                }
            }

            Rectangle {
                anchors.fill: face
                visible: card.held || card.target || card.hovered
                color: "transparent"
                border.width: 2 * root.px
                border.color: card.target ? "#ffffff" : "#8c8c8c"
            }
        }
    }

    Repeater {
        model: effects

        Item {
            id: effect

            required property int index
            required property real cx
            required property real cy
            required property string label
            required property int points
            property real progress: 0
            readonly property var palette: ["#ffffff", "#d0d0d0", "#a6a6a6", "#8a8a8a", "#bdbdbd", "#e6e6e6"]

            x: cx
            y: cy
            z: 20

            NumberAnimation on progress {
                to: 1
                duration: 1600
                onFinished: effects.remove(effect.index)
            }

            Repeater {
                model: 64

                Rectangle {
                    required property int index
                    readonly property real angle: index * 2.39996
                    readonly property real eased: 1 - Math.pow(1 - Math.min(1, effect.progress * 1.8), 3)
                    readonly property real reach: eased * root.px * (70 + index * 37 % 150)

                    width: root.px * (3 + index % 3 * 3)
                    height: width
                    x: root.snap(Math.cos(angle) * reach)
                    y: root.snap(Math.sin(angle) * reach + effect.progress * effect.progress * root.px * 90)
                    color: effect.palette[index % 6]
                    visible: effect.progress < 0.55 || (Math.floor(effect.progress * 40) + index) % 2
                }
            }

            Column {
                x: -width / 2
                y: -height / 2 - Math.round(effect.progress * 12) * 2 * root.px
                visible: effect.progress < 0.85 || Math.floor(effect.progress * 50) % 2

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.family: "Pixelify Sans"
                    font.bold: true
                    font.pixelSize: root.px * 34
                    color: "#ffffff"
                    style: Text.Outline
                    styleColor: "#000000"
                    text: "q.e.d.  +" + effect.points
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.family: "Departure Mono"
                    font.pixelSize: root.px * 11
                    color: "white"
                    style: Text.Outline
                    styleColor: "#000000"
                    text: effect.label
                }
            }
        }
    }
}

import QtQuick
import "pairs.js" as Pairs

// Drag a Satz onto its Beweis (or the other way round) to prove it.
Item {
    id: root

    property int score: 0
    property int solved: 0
    property int combo: 0
    property real clock: 0
    property bool dragging: false
    property list<Item> cardItems
    readonly property int px: Math.max(1, Math.round(height / 720))
    readonly property int pairCount: width >= 2200 ? 5 : 4
    readonly property int slotColumns: width >= 2200 ? 4 : 3
    readonly property int slotRows: 4
    property var deck: []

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

    function freeSlot() {
        const used = [];
        for (let i = 0; i < cards.count; i++)
            used.push(cards.get(i).slot);
        const free = shuffled(slotColumns * slotRows).filter(s => !used.includes(s));
        return free[0] ?? 0;
    }

    function deal() {
        if (deck.length === 0) {
            const onTable = [];
            for (let i = 0; i < cards.count; i++)
                onTable.push(cards.get(i).pair);
            deck = shuffled(Pairs.names.length).filter(p => !onTable.includes(p));
        }
        const next = deck[0];
        deck = deck.slice(1);
        cards.append({ pair: next, proof: false, slot: freeSlot() });
        cards.append({ pair: next, proof: true, slot: freeSlot() });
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
            while (cards.count < root.pairCount * 2)
                root.deal();
        }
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
        anchors.fill: parent
        clock: root.clock
        px: root.px
        landscape: true
    }

    Column {
        x: root.px * 14
        y: root.px * 34
        spacing: root.px * 2

        Text {
            font.family: "Departure Mono"
            font.pixelSize: root.px * 11
            color: "#ffec27"
            style: Text.Raised
            styleColor: "#080414"
            text: "SCORE " + String(root.score).padStart(6, "0") + "   q.e.d. " + root.solved
        }
        Text {
            font.family: "Departure Mono"
            font.pixelSize: root.px * 11
            color: root.combo > 1 ? "#ff77a8" : "#b57bff"
            style: Text.Raised
            styleColor: "#080414"
            text: root.combo > 1 ? "COMBO x" + Math.min(5, root.combo) : "Satz + Beweis = q.e.d."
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
            required property int slot
            readonly property real cellW: root.width / root.slotColumns
            readonly property real cellH: (root.height - root.px * 100) / root.slotRows
            readonly property bool held: mouse.drag.active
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

            Component.onCompleted: {
                const roomX = Math.max(0, cellW - width);
                const roomY = Math.max(0, cellH - height);
                x = root.snap(Math.min(root.width - width, (slot % root.slotColumns) * cellW + Math.random() * roomX));
                y = root.snap(root.px * 50 + Math.floor(slot / root.slotColumns) * cellH + Math.random() * roomY);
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
                color: "#080414"
                opacity: card.held ? 0.6 : 0
            }

            Image {
                id: face

                y: card.bob - (card.held ? 4 * root.px : 0)
                width: parent.width
                height: parent.height
                source: (card.proof ? "proofs/" : "theorems/") + card.pair + ".png"
                smooth: false
                scale: entry

                property real entry: 0

                SequentialAnimation on entry {
                    PauseAnimation { duration: Math.random() * 400 }
                    PropertyAction { value: 0.5 }
                    PauseAnimation { duration: 60 }
                    PropertyAction { value: 1.15 }
                    PauseAnimation { duration: 60 }
                    PropertyAction { value: 1 }
                }
            }

            Rectangle {
                anchors.fill: face
                visible: card.held || card.target || mouse.containsMouse
                color: "transparent"
                border.width: 2 * root.px
                border.color: card.target ? "#ffec27" : "#ffffff"
            }

            MouseArea {
                id: mouse

                property Item partner: null

                function setPartner(next) {
                    if (partner)
                        partner.target = false;
                    partner = next;
                    if (partner)
                        partner.target = true;
                }

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                drag.target: card
                drag.threshold: 2
                drag.minimumX: 0
                drag.minimumY: 0
                drag.maximumX: root.width - card.width
                drag.maximumY: root.height - card.height
                onPositionChanged: {
                    if (drag.active)
                        setPartner(root.partnerFor(card));
                }
                onReleased: {
                    setPartner(null);
                    card.x = root.snap(card.x);
                    card.y = root.snap(card.y);
                    root.drop(card);
                }
                onCanceled: setPartner(null)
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
            readonly property var palette: ["#29adff", "#ff77a8", "#00e436", "#ffa300", "#b57bff", "#ffec27"]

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
                    color: "#ffec27"
                    style: Text.Outline
                    styleColor: "#080414"
                    text: "q.e.d.  +" + effect.points
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.family: "Departure Mono"
                    font.pixelSize: root.px * 11
                    color: "white"
                    style: Text.Outline
                    styleColor: "#080414"
                    text: effect.label
                }
            }
        }
    }
}

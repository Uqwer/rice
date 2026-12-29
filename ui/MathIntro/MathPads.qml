import QtQuick
import Quickshell

// Invisible mouse handles for the cards. The cards are drawn in niri's backdrop, which gets no input.
Item {
    id: root

    required property MathDesk desk

    MouseArea {
        x: root.desk.moon.x
        y: root.desk.moon.y
        width: root.desk.moon.width
        height: root.desk.moon.height
        onClicked: root.desk.moon.speak()
    }

    Repeater {
        model: ScriptModel {
            values: Array.from(root.desk.cardItems)
        }

        MouseArea {
            id: pad

            required property var modelData
            property Item partner: null
            property point grab
            property bool moved: false

            function setPartner(next) {
                if (partner)
                    partner.target = false;
                partner = next;
                if (partner)
                    partner.target = true;
            }

            function letGo() {
                setPartner(null);
                if (modelData)
                    modelData.held = false;
                moved = false;
            }

            x: modelData?.x ?? 0
            y: modelData?.y ?? 0
            z: modelData?.z ?? 0
            width: modelData?.width ?? 0
            height: modelData?.height ?? 0
            enabled: !root.desk.shuffling
            hoverEnabled: true
            cursorShape: moved ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            onContainsMouseChanged: if (modelData)
                modelData.hovered = containsMouse
            onPressed: event => grab = Qt.point(event.x, event.y)
            onPositionChanged: event => {
                if (!pressed || !modelData)
                    return;
                const dx = event.x - grab.x;
                const dy = event.y - grab.y;
                if (!moved && Math.abs(dx) + Math.abs(dy) < 3)
                    return;
                moved = true;
                modelData.held = true;
                modelData.x = Math.max(0, Math.min(root.desk.playWidth - width, modelData.x + dx));
                modelData.y = Math.max(0, Math.min(root.height - height, modelData.y + dy));
                setPartner(root.desk.partnerFor(modelData));
            }
            onReleased: {
                const card = modelData;
                const dropped = moved;
                letGo();
                if (!card || !dropped)
                    return;
                card.x = root.desk.snap(card.x);
                card.y = root.desk.snap(card.y);
                root.desk.drop(card);
            }
            onCanceled: letGo()
        }
    }
}

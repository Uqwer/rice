import QtQuick

Item {
    id: root

    property real progress: 0
    readonly property int px: Math.max(1, Math.round(height / 720))
    readonly property int block: px * 8
    readonly property real reach: Math.sqrt(width * width + height * height) / 2
    readonly property real hole: Math.round(progress * (reach + 60) / block) * block
    readonly property real cover: reach + 600
    readonly property var palette: ["#ff5566", "#ffa300", "#ffec27", "#00e436", "#29adff", "#b57bff", "#ff77a8"]

    signal finished

    function start() {
        opening.start();
    }

    clip: true

    NumberAnimation {
        id: opening
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: 1400
        easing.type: Easing.InOutQuad
        onFinished: root.finished()
    }

    // Drawn on a tiny canvas and enlarged, which gives the edge its big square pixels.
    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: false
        layer.textureSize: Qt.size(Math.ceil(width / root.block), Math.ceil(height / root.block))

        Rectangle {
            anchors.centerIn: parent
            width: 2 * (root.hole + root.cover)
            height: width
            radius: width / 2
            antialiasing: false
            color: "transparent"
            border.color: "black"
            border.width: root.cover
        }

        Repeater {
            model: root.palette

            Rectangle {
                required property int index
                required property string modelData

                anchors.centerIn: parent
                width: 2 * (root.hole + (index + 1) * root.block * 2)
                height: width
                radius: width / 2
                antialiasing: false
                color: "transparent"
                border.color: modelData
                border.width: root.block * 2
                visible: root.progress > 0
            }
        }
    }

    Repeater {
        model: 26

        Image {
            required property int index
            readonly property real angle: index * 2.39996
            readonly property real distance: root.hole * 1.1 + root.px * (90 + (index % 4) * 80)

            source: "cards/" + (index * 5 % 42) + ".png"
            smooth: false
            width: implicitWidth * root.px
            height: implicitHeight * root.px
            x: Math.round((root.width / 2 + Math.cos(angle) * distance - width / 2) / root.px) * root.px
            y: Math.round((root.height / 2 + Math.sin(angle) * distance - height / 2) / root.px) * root.px
            scale: 0.5 + Math.floor(root.progress * 6) / 4
            visible: root.progress > 0.03
        }
    }
}

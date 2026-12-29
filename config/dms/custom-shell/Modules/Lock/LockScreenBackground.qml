// Custom lock screen background: animated monochrome ASCII math field.
// Everything else in DMS (PAM auth, widgets, animations) is unchanged.

import QtQuick

Item {
    id: root

    property string screenName: ""
    property bool asynchronous: false
    readonly property bool ready: true
    readonly property string renderKey: "ascii-math-" + screenName + "-" + Math.round(width) + "x" + Math.round(height)

    AsciiMathBackground {
        anchors.fill: parent
    }
}

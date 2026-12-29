import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            anchors {
                left: true
                right: true
                top: true
                bottom: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "math-reveal"
            color: "transparent"
            mask: Region {}

            MathReveal {
                id: reveal
                anchors.fill: parent
                onFinished: Qt.quit()
            }

            Timer {
                interval: 900
                running: true
                onTriggered: reveal.start()
            }
        }
    }

    // Never leave the desktop covered if an animation stalls.
    Timer {
        interval: 5000
        running: true
        onTriggered: Qt.quit()
    }
}

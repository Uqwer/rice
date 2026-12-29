import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: shell

    property int combo: 0

    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/math-desk.json"
        printErrors: false
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: saved
            property int score: 0
            property int solved: 0
        }
    }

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
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "math-desk"
            color: "#0a0520"

            // Only the cards take the mouse, the rest falls through to the DMS desktop.
            mask: Region {
                regions: regions.instances
            }

            Variants {
                id: regions
                model: desk.cardItems

                Region {
                    required property var modelData
                    item: modelData
                }
            }

            MathDesk {
                id: desk
                anchors.fill: parent
                score: saved.score
                solved: saved.solved
                combo: shell.combo
                onProved: points => {
                    shell.combo++;
                    saved.score += points;
                    saved.solved++;
                }
                onRefuted: shell.combo = 0
            }
        }
    }
}

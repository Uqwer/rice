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

    signal eggRequested(string name)

    // dms qs -p <this file> ipc call math egg pi|zeno|euler|pascal|fibonacci|fourier
    IpcHandler {
        target: "math"

        function egg(name: string): void {
            shell.eggRequested(name);
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: display

            required property var modelData

            // Everything visible. niri pins this to its backdrop, so it looks the same in the overview.
            PanelWindow {
                screen: display.modelData
                anchors {
                    left: true
                    right: true
                    top: true
                    bottom: true
                }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Background
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                WlrLayershell.namespace: "math-backdrop"
                color: "#000000"
                mask: Region {}

                MathDesk {
                    id: board
                    anchors.fill: parent
                    infoSidebar: display.modelData.name === "DP-3"
                    score: saved.score
                    solved: saved.solved
                    combo: shell.combo
                    onProved: points => {
                        shell.combo++;
                        saved.score += points;
                        saved.solved++;
                    }
                    onRefuted: shell.combo = 0

                    Connections {
                        target: shell
                        function onEggRequested(name) {
                            board.egg(name);
                        }
                    }
                }
            }

            // Transparent, only catches the mouse on the cards. The rest falls through to the DMS desktop.
            PanelWindow {
                screen: display.modelData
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
                color: "transparent"
                mask: Region {
                    regions: regions.instances
                }

                Variants {
                    id: regions
                    model: [board.moon, ...board.cardItems]

                    Region {
                        required property var modelData
                        x: Math.round(modelData?.x ?? 0)
                        y: Math.round(modelData?.y ?? 0)
                        width: Math.round(modelData?.width ?? 0)
                        height: Math.round(modelData?.height ?? 0)
                    }
                }

                MathPads {
                    anchors.fill: parent
                    desk: board
                }
            }
        }
    }
}

// Monochrome ASCII math screensaver.
// Activates after idleSeconds (default 5 min), or on demand:
//   dms qs -p <this file> ipc call screensaver activate
// Any key, mouse move, click or scroll dismisses it.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: shell

    property bool active: false
    property bool checkingLock: false
    readonly property int idleSeconds: {
        const raw = Number(Quickshell.env("ASCII_SCREENSAVER_IDLE") || 0);
        return raw > 0 ? raw : 300;
    }

    function activate() {
        if (!active)
            active = true;
    }

    function dismiss() {
        if (active)
            active = false;
    }

    function maybeShow() {
        if (active || checkingLock)
            return;
        checkingLock = true;
        lockCheck.running = true;
    }

    Process {
        id: lockCheck
        property bool gotOutput: false
        command: ["sh", "-c", "dms ipc call lock isLocked 2>/dev/null | head -n1"]

        onRunningChanged: {
            if (running)
                gotOutput = false;
        }

        stdout: SplitParser {
            onRead: data => {
                lockCheck.gotOutput = true;
                const locked = data.trim() === "true";
                shell.checkingLock = false;
                if (!locked)
                    shell.activate();
            }
        }

        onExited: {
            shell.checkingLock = false;
            if (!lockCheck.gotOutput)
                shell.activate();
        }
    }

    IpcHandler {
        target: "screensaver"

        function activate(): void {
            shell.activate();
        }
        function dismiss(): void {
            shell.dismiss();
        }
        function toggle(): void {
            if (shell.active)
                shell.dismiss();
            else
                shell.activate();
        }
        function status(): string {
            return JSON.stringify({
                active: shell.active,
                idleSeconds: shell.idleSeconds
            });
        }
    }

    IdleMonitor {
        timeout: shell.idleSeconds
        respectInhibitors: true
        enabled: !shell.active
        onIsIdleChanged: {
            if (!enabled || !isIdle)
                return;
            shell.maybeShow();
        }
    }

    Variants {
        model: shell.active ? Quickshell.screens : []

        Scope {
            id: screenScope
            required property var modelData

            PanelWindow {
                id: saverWindow
                screen: screenScope.modelData
                color: "#000000"
                visible: shell.active

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "ascii-screensaver"
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

                GlegleFourier {
                    anchors.fill: parent
                    animate: shell.active
                }

                FocusScope {
                    id: keyLayer
                    anchors.fill: parent
                    focus: true
                    Keys.onPressed: event => {
                        shell.dismiss();
                        event.accepted = true;
                    }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.AllButtons
                    cursorShape: Qt.BlankCursor

                    property bool armed: false
                    property real lastX: -1
                    property real lastY: -1

                    onPositionChanged: event => {
                        if (!armed)
                            return;
                        if (lastX < 0) {
                            lastX = event.x;
                            lastY = event.y;
                            return;
                        }
                        if (Math.abs(event.x - lastX) > 4 || Math.abs(event.y - lastY) > 4)
                            shell.dismiss();
                    }
                    onClicked: shell.dismiss()
                    onWheel: shell.dismiss()
                    onEntered: {
                        if (armed) {
                            lastX = mouseX;
                            lastY = mouseY;
                        }
                    }

                    Timer {
                        interval: 250
                        running: true
                        onTriggered: {
                            mouseArea.armed = true;
                            mouseArea.lastX = mouseArea.containsMouse ? mouseArea.mouseX : -1;
                            mouseArea.lastY = mouseArea.containsMouse ? mouseArea.mouseY : -1;
                        }
                    }
                }

                Connections {
                    target: saverWindow
                    function onVisibleChanged() {
                        if (saverWindow.visible)
                            keyLayer.forceActiveFocus();
                    }
                }
            }
        }
    }
}

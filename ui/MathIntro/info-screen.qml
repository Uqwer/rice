// Fixed monochrome information screen on the right side of the LG main monitor.
// Data is collected by rice/info-screen-data.py into ~/.local/state/math-info/info.json.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: shell

    property var data: ({})
    property date now: new Date()

    readonly property string primary: "#ffffff"
    readonly property string secondary: "#c4c4c4"
    readonly property string dim: "#7a7a7a"

    Timer {
        interval: 500
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: shell.now = new Date()
    }

    Process {
        id: reader
        command: ["cat", Quickshell.env("HOME") + "/.local/state/math-info/info.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d && typeof d === "object")
                        shell.data = d;
                } catch (e) {
                }
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (!reader.running)
                reader.running = true;
        }
    }

    Variants {
        model: Quickshell.screens.filter(s => s.name === "DP-3")

        PanelWindow {
            id: win
            required property var modelData

            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "math-info-screen"
            anchors { top: true; left: true; right: true; bottom: true }
            mask: Region {}

            readonly property real sidebarX: Math.round(width * 0.72)
            readonly property real fontPx: Math.max(13, Math.round(height / 86))
            readonly property real lineH: fontPx * 1.42

            Rectangle {
                x: win.sidebarX
                y: 0
                width: win.width - win.sidebarX + 1
                height: win.height
                color: "#000000"
            }

            Rectangle {
                x: win.sidebarX
                y: 0
                width: 1
                height: win.height
                color: "#66ffffff"
            }

            Column {
                id: content

                x: win.sidebarX + Math.round(win.width * 0.011)
                y: 58
                width: Math.round(win.width * 0.258)
                spacing: 0

                readonly property real bodyPx: win.fontPx
                readonly property real headPx: win.fontPx + 1

                component Rule: Rectangle {
                    width: content.width
                    height: 1
                    color: "#33ffffff"
                }

                component Gap: Item {
                    property real h: 9
                    width: 1
                    height: h
                }

                component Head: Text {
                    width: content.width
                    color: shell.primary
                    font.family: "Departure Mono"
                    font.pixelSize: content.headPx
                    font.bold: true
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }

                component Body: Text {
                    width: content.width
                    color: shell.secondary
                    font.family: "Departure Mono"
                    font.pixelSize: content.bodyPx
                    wrapMode: Text.WordWrap
                    lineHeight: 1.12
                }

                Head { text: "// INFORMATION" }
                Gap { h: 2 }

                Text {
                    width: content.width
                    color: shell.primary
                    font.family: "Departure Mono"
                    font.pixelSize: Math.round(content.bodyPx * 3.35)
                    font.bold: true
                    text: Qt.formatTime(shell.now, "HH:mm")
                }

                Text {
                    width: content.width
                    color: shell.secondary
                    font.family: "Departure Mono"
                    font.pixelSize: content.bodyPx
                    text: Qt.locale("en_US").toString(shell.now, "ddd dd MMM yyyy").toUpperCase()
                }

                Gap { h: 8 }
                Rule {}
                Gap { h: 8 }

                Head { text: "WEATHER // GRAZ" }
                Body {
                    text: {
                        const w = shell.data.weather || {};
                        return (w.temp ?? "--") + "°C  " + String(w.desc ?? "--").toUpperCase()
                            + "   RH " + (w.humidity ?? "--") + "%";
                    }
                }
                Repeater {
                    model: (shell.data.weather && shell.data.weather.days) ? shell.data.weather.days : []
                    delegate: Text {
                        required property var modelData
                        width: content.width
                        color: shell.secondary
                        font.family: "Departure Mono"
                        font.pixelSize: content.bodyPx
                        text: {
                            const d = modelData;
                            const t = String(d.min) + "°.." + String(d.max) + "°";
                            const p = d.prob > 0 ? "  " + d.prob + "%" : "";
                            return d.day + "  " + t + "  " + String(d.desc).toUpperCase() + p;
                        }
                    }
                }

                Gap { h: 8 }
                Rule {}
                Gap { h: 8 }

                Head { text: "STUDO CALENDAR" }
                Text {
                    width: content.width
                    color: shell.dim
                    font.family: "Departure Mono"
                    font.pixelSize: content.bodyPx - 1
                    elide: Text.ElideRight
                    text: {
                        const c = shell.data.calendar || {};
                        return "sync: " + String(c.source || "--") + "   [U] uni  [L] local";
                    }
                }

                Repeater {
                    model: (shell.data.calendar && shell.data.calendar.events) ? shell.data.calendar.events : []
                    delegate: Column {
                        required property var modelData
                        width: content.width
                        spacing: 0

                        Text {
                            width: content.width
                            color: shell.primary
                            font.family: "Departure Mono"
                            font.pixelSize: content.bodyPx
                            elide: Text.ElideRight
                            text: "[" + (modelData.tag || "U") + "] " + modelData.when + "  " + modelData.title
                        }
                    }
                }

                Gap { h: 8 }
                Rule {}
                Gap { h: 8 }

                Head { text: "NEWS" }
                Text {
                    width: content.width
                    color: shell.dim
                    font.family: "Departure Mono"
                    font.pixelSize: content.bodyPx - 1
                    text: String((shell.data.news && shell.data.news.source) || "--")
                }

                Repeater {
                    model: (shell.data.news && shell.data.news.items) ? shell.data.news.items : []
                    delegate: Text {
                        required property var modelData
                        width: content.width
                        color: shell.secondary
                        font.family: "Departure Mono"
                        font.pixelSize: content.bodyPx
                        wrapMode: Text.WordWrap
                        lineHeight: 1.12
                        text: "[" + modelData.tag + "] " + modelData.title
                    }
                }

                Gap { h: 8 }
                Rule {}
                Gap { h: 8 }

                Head { text: "SYSTEM // LG" }
                Body {
                    text: {
                        const s = shell.data.system || {};
                        return "CPU " + (s.cpu ?? "--") + "%  " + (s.cpu_temp ?? "--")
                            + "   GPU " + (s.gpu_temp ?? "--");
                    }
                }
                Body {
                    text: {
                        const s = shell.data.system || {};
                        return "MEM " + (s.mem ?? "--") + "%  " + (s.mem_detail ?? "--")
                            + "   SWAP " + (s.swap ?? "--");
                    }
                }
                Body {
                    text: {
                        const s = shell.data.system || {};
                        return "DISK " + (s.disk ?? "--") + "%  " + (s.disk_detail ?? "--")
                            + "   UP " + (s.uptime ?? "--");
                    }
                }
            }
        }
    }
}

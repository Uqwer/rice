import QtQuick
import Quickshell
import Quickshell.Io
import qs.Modules.Plugins

PluginComponent {
    id: root
    property string folder: Quickshell.env("HOME") + "/.local/share/rune-opencode.stable/plugin-data/voice-dictation/"
    property string mode: "off"
    property double stamp: 0
    property bool online: false
    readonly property bool armed: online && mode !== "off"
    pillActive: armed
    pillIcon: !online ? "help" : armed ? "mic" : "mic_off"
    pillText: "Jarvis " + (online ? mode : "?")
    pillClickAction: () => {
        request.setText(Date.now() + " " + (armed ? "off" : "on"))
        Quickshell.execDetached(["bash","-c","pgrep -u \"$UID\" -x opencode >/dev/null || exec /usr/bin/opencode"])
    }
    FileView { id: request; path: root.folder + "request" }
    FileView {
        id: statusFile
        path: root.folder + "status"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const parts = text().trim().split(" ")
            root.stamp = Number(parts[0])
            root.mode = parts[1] || "off"
            root.online = Math.abs(Date.now()-root.stamp) < 6500
        }
    }
    Timer {
        running: true
        repeat: true
        interval: 1000
        onTriggered: root.online = Math.abs(Date.now()-root.stamp) < 6500
    }
}

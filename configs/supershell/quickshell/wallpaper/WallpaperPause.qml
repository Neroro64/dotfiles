import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../services"

// Pauses mpvpaper while the focused workspace has windows. Replaces mpvpaper's
// own `-a ACTIVE`, which reads the foreign-toplevel `activated` flag — Hyprland
// leaves that set on the last window after switching to an empty workspace, so
// the wallpaper stayed paused on an empty desktop. (Hidden-by-fullscreen/lock
// is still mpvpaper's `-p`.)
//
// Window count comes from hyprctl rather than Hyprland.focusedWorkspace, which
// doesn't follow switches under the lua config (see services/Hypr.qml).
Scope {
    id: root

    readonly property string socket: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/mpvpaper.sock"

    property bool covered: true

    function send() {
        ipc.command = ["sh", "-c", "printf '%s\\n' \"$1\" | socat - \"$2\" >/dev/null 2>&1", "wallpaper-pause",
                       JSON.stringify({ command: ["set_property", "pause", root.covered] }), root.socket];
        ipc.running = true;
    }

    function check() {
        if (query.running)
            again = true;
        else
            query.running = true;
    }

    property bool again: false

    onCoveredChanged: send()

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            switch (event.name) {
            case "workspacev2":
            case "focusedmonv2":
            case "openwindow":
            case "closewindow":
            case "movewindowv2":
                root.check();
                break;
            }
        }
    }

    // A fresh mpvpaper (login, or a swap that had to restart it) starts
    // playing; tell it again once the swap settles.
    Connections {
        target: Wallpapers
        function onApplyingChanged() {
            if (!Wallpapers.applying)
                settle.restart();
        }
    }

    // Quickshell and mpvpaper start together at login; give the socket a moment.
    Timer {
        id: settle
        interval: 1500
        running: true
        onTriggered: root.send()
    }

    Component.onCompleted: check()

    Process {
        id: query

        command: ["hyprctl", "-j", "activeworkspace"]

        stdout: StdioCollector {
            waitForEnd: true

            onStreamFinished: {
                try {
                    root.covered = JSON.parse(text).windows > 0;
                } catch (error) {}
            }
        }

        onExited: if (root.again) {
            root.again = false;
            running = true;
        }
    }

    Process {
        id: ipc
    }
}

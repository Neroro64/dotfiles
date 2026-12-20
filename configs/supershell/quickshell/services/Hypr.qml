pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Workspace state for the overlay's workspace dots.
//
// Quickshell only learns which workspace is focused by watching the event
// stream, so on a cold start it knows nothing. It is seeded from hyprctl once
// and tracked from events after that.
Singleton {
    id: root

    property int focusedWorkspace: -1

    // Five workspaces always get a dot. Anything beyond that appears as soon
    // as it exists and drops off again when it empties.
    readonly property int persistentWorkspaces: 5

    property var workspaceIds: [1, 2, 3, 4, 5]

    // Ids Hyprland is currently holding open. A workspace only exists while it
    // has windows on it (or is the focused one), which is exactly the
    // occupied/empty distinction the dots draw.
    property var liveIds: []

    function isOccupied(id) {
        return root.liveIds.indexOf(id) !== -1;
    }

    function rebuildWorkspaces() {
        const live = [];
        for (const workspace of Hyprland.workspaces.values) {
            // Special workspaces (scratchpads) carry negative ids and are not
            // somewhere you switch to by number.
            if (workspace.id > 0)
                live.push(workspace.id);
        }

        const ids = [];
        for (let id = 1; id <= root.persistentWorkspaces; id++)
            ids.push(id);

        for (const id of live) {
            if (ids.indexOf(id) === -1)
                ids.push(id);
        }

        // The focused workspace always gets a dot, even in the moment before
        // Hyprland reports it as existing.
        if (root.focusedWorkspace > 0 && ids.indexOf(root.focusedWorkspace) === -1)
            ids.push(root.focusedWorkspace);

        ids.sort((a, b) => a - b);

        root.liveIds = live;
        root.workspaceIds = ids;
    }

    onFocusedWorkspaceChanged: root.rebuildWorkspaces()

    Connections {
        target: Hyprland.workspaces

        function onValuesChanged() {
            root.rebuildWorkspaces();
        }
    }

    // The lua config needs hl.dsp (a plain "workspace 3" is a lua syntax
    // error); the plain form is kept for a hyprland.conf setup.
    function focusWorkspace(id) {
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({workspace=\"" + id + "\"})");
        else
            Hyprland.dispatch("workspace " + id);
    }

    Component.onCompleted: {
        workspaceQuery.running = true;
        Hyprland.refreshWorkspaces();
        root.rebuildWorkspaces();
    }

    Process {
        id: workspaceQuery

        command: ["hyprctl", "-j", "activeworkspace"]

        stdout: StdioCollector {
            waitForEnd: true

            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (typeof data.id === "number")
                        root.focusedWorkspace = data.id;
                } catch (error) {
                    console.warn("hypr: could not read the active workspace");
                }
            }
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            switch (event.name) {
            case "workspacev2":
                // "id,name"
                root.focusedWorkspace = parseInt(event.data.split(",")[0], 10);
                break;

            case "focusedmonv2":
                // "monitor,workspaceid"
                root.focusedWorkspace = parseInt(event.data.split(",")[1], 10);
                break;

            case "createworkspacev2":
            case "destroyworkspacev2":
                // The model refreshes itself off these too; asking again costs
                // one socket round trip and closes the window where a dot
                // lingers for a workspace that has just emptied.
                Hyprland.refreshWorkspaces();
                break;
            }
        }
    }
}

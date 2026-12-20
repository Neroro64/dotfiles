pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Wallpapers in ~/Pictures/Walls: discovery, cached previews, which one is
// live, and swapping it (scripts/set-wallpaper.sh drives mpvpaper).
Singleton {
    id: root

    readonly property string directory: Quickshell.env("HOME") + "/Pictures/Walls"
    readonly property string script: Quickshell.shellDir + "/scripts/set-wallpaper.sh"

    // Absolute paths, name-sorted, as found by the scan below.
    property var files: []
    property var previews: ({})

    // Played rather than shown: by mpvpaper on the desktop, by QtMultimedia on
    // the lock screen. Gifs count: Image would only draw their first frame.
    function isVideo(path) {
        return /\.(mp4|webm|mkv|mov|gif)$/i.test(path || "");
    }

    function url(path) {
        return "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/");
    }

    function preview(path) {
        if (root.previews[path])
            return root.previews[path];
        // Videos can't be decoded by Image; wait for their cached frame.
        if (/\.(mp4|webm|mkv|mov)$/i.test(path))
            return "";
        return "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/");
    }

    // The persisted desktop choice.
    property string current: ""

    // True until the script exits. The wheel stops taking clicks meanwhile,
    // so a double-click cannot race two swaps.
    property bool applying: false

    function isCurrent(path) {
        return path.length > 0 && path === root.current;
    }

    // ─── the list ────────────────────────────────────────────────────

    function refresh() {
        if (!scan.running)
            scan.running = true;
    }

    Process {
        id: scan

        running: true

        // Pass the directory as an argument; filenames never become shell code.
        command: ["sh", "-c", "find -L \"$1\" -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' -o -iname '*.gif' \\) -print0 | sort -z", "wallpaper-scan", root.directory]

        stdout: StdioCollector {
            waitForEnd: true

            onStreamFinished: {
                const found = text.split("\0").filter(line => line.length > 0);
                root.files = found;
                if (!thumbnails.running)
                    thumbnails.running = true;
            }
        }
    }

    Process {
        id: thumbnails
        command: ["bash", Quickshell.shellDir + "/scripts/cache-wallpapers.sh",
                  root.directory, (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/quickshell/wallpapers"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const parts = text.split("\0");
                const result = {};
                for (let i = 0; i + 2 < parts.length; i += 3)
                    result[parts[i]] = "file://" + parts[i + 1].split("/").map(part => encodeURIComponent(part)).join("/") + "?v=" + parts[i + 2];
                root.previews = result;
            }
        }
    }

    // ─── which one is live ───────────────────────────────────────────

    // Written by set-wallpaper.sh: one absolute path, nothing else.
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/supershell-wallpaper/current"

        preload: true
        blockLoading: true
        watchChanges: true

        onFileChanged: reload()
        onTextChanged: root.current = text().trim()
    }

    // ─── live preview on the desktop ─────────────────────────────────

    // Swaps what mpvpaper shows without persisting it (the wheel calls this
    // while turning). Coalesced: only the latest request runs next.
    property string pendingShow: ""

    function show(path) {
        if (path.length === 0)
            return;
        root.pendingShow = path;
        if (!peek.running)
            peek.next();
    }

    Process {
        id: peek

        property string target: ""

        function next() {
            target = root.pendingShow;
            command = ["bash", root.script, "--preview", target];
            running = true;
        }

        onExited: if (root.pendingShow !== target) next()
    }

    // ─── the swap ────────────────────────────────────────────────────

    function apply(path) {
        if (root.applying || path.length === 0)
            return;
        root.applying = true;
        swap.wallpaper = path;
        swap.command = ["bash", root.script, path];
        swap.running = true;
    }

    Process {
        id: swap
        property string wallpaper: ""

        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) console.warn("wallpaper:", text.trim())
        }

        onExited: code => {
            if (code === 0)
                root.current = swap.wallpaper;
            root.applying = false;
        }
    }
}

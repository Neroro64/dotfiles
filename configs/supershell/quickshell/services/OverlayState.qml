pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../theme"

// The super overlay's state machine (docs/super-overlay.md → Modes).
//
//   hidden ──Super down──▶ peek ──Super up──▶ hidden
//      │                     │
//      └──────jump(tile)─────┴──▶ latch ──close / Esc──▶ hidden
//
// Super down/up comes from scripts/super-watch.py (shell.qml). Super+<key>
// actions are Hyprland `global` binds → GlobalShortcut in shell.qml.
Singleton {
    id: root

    // "hidden" | "peek" | "latch"
    property string mode: "hidden"
    // "" | "launcher" | "clipboard" | "wifi" | "bt" | "notifications"
    property string tile: ""
    // Monitor name the overlay opened on (focused monitor only).
    property string screenName: ""
    // Set BEFORE `mode` changes: true when closing/hiding, false when opening.
    // Animations pick their curve from this (a binding on `mode`/`latched`
    // itself is still stale when the Behavior starts).
    property bool leaving: false
    // Last tile that was latched, so content can finish its exit morph.
    property string lastTile: ""

    // No notifications: the column (rows 1–2, 252 tall) centres on screen
    // instead of hanging from overlayTop. Set by Overlay.qml; the lock
    // morph reads columnY() to find the clock's slot.
    property bool compact: false
    // Wallpaper wheel open: a glass strip on its own surface, 12px under the
    // column as it already is (the overlay itself doesn't move or change).
    property bool wheel: false
    readonly property int wheelH: 140
    // Column height, set by Overlay.qml.
    property real gridHeight: 252
    function wheelY(screenH) {
        return Math.min(columnY(screenH) + gridHeight + 12, screenH - wheelH - 24);
    }
    function columnY(screenH) {
        return compact ? Math.round((screenH - 252) / 2) : Math.round(screenH * Theme.overlayTop);
    }

    // Super+Y: keep (or bring up) the peek around the wheel; a latched tile
    // morphs back first.
    function openWheel() {
        if (mode === "hidden")
            screenName = focusedScreen();
        leaving = false;
        tile = "";
        mode = "peek";
        wheel = true;
    }

    readonly property bool shown: mode !== "hidden"

    // Wifi / bt card holds the overlay: while latched, and through the close
    // fade after it (the card just fades out with the overlay, the grid
    // doesn't come back first). Cleared once the overlay has faded out
    // (Overlay.qml resets `leaving`).
    readonly property bool netHeld: (mode === "latch" && (tile === "wifi" || tile === "bt"))
        || (leaving && mode === "hidden" && (lastTile === "wifi" || lastTile === "bt"))
    readonly property bool latched: mode === "latch"

    readonly property var tiles: ["launcher", "clipboard", "wifi", "bt", "notifications"]

    function focusedScreen() {
        const m = Hyprland.focusedMonitor;
        return m ? m.name : "";
    }

    // Super down.
    function peek() {
        if (mode !== "hidden")
            return;
        screenName = focusedScreen();
        leaving = false;
        mode = "peek";
    }

    // Super up. A latched tile stays open.
    function release() {
        if (mode !== "peek")
            return;
        leaving = true;
        mode = "hidden";
    }

    function jump(name) {
        if (tiles.indexOf(name) < 0)
            return;
        if (mode === "hidden")
            screenName = focusedScreen();
        leaving = false;
        lastTile = name;
        tile = name;
        mode = "latch";
    }

    // Esc / click outside / lock: everything closes.
    function close() {
        leaving = true;
        mode = "hidden";
        tile = "";
    }
}

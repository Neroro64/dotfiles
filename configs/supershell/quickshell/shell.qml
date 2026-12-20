pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Networking
import "services"
import "overlay"
import "lock"
import "popups"
import "wallpaper"

// Every surface in one process, so they are warm when a key is pressed.
//
//   services/    singletons: system state + backends (no UI)
//   overlay/     the super overlay (peek / latch tiles)
//   lock/        session lock + the overlay→lock morph
//   popups/      always-on small surfaces: toasts, OSD, recording pill
//   wallpaper/   wallpaper wheel + pause-on-busy-workspace
//   components/  shared UI pieces (glass tiles, rows, icons, animations)
//   scripts/     helper processes; qsctl.sh starts / restarts the shell
ShellRoot {
    id: root

    // Volume and mute do not populate on these nodes unless something is
    // holding them; the overlay and OSD read both.
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    // Singletons are created on first use. These do background work from
    // startup (librepods for AirPods battery, the Taildrop receive loop).
    readonly property var backgroundServices: [AirPods, Taildrop]

    // ─── super overlay ───────────────────────────────────────────────
    //
    // Hold Super → peek, release → hide. Super down/up comes from evdev
    // (scripts/super-watch.py) because Hyprland loses the Super release once
    // another key went down. Super+<key> actions are Hyprland `global` binds
    // (config/hypr/hyprland.lua → hl.dsp.global("quickshell:<name>")), handled
    // in-process below: no `quickshell ipc call` spawn per key.

    function superChanged(down) {
        if (down) {
            if (!Lock.locked)
                OverlayState.peek();
        } else {
            OverlayState.release();
            wallpaperWheel.applyFocused();   // the wheel applies on Super up
        }
    }

    Process {
        id: superWatch
        running: true
        command: ["python3", Quickshell.shellDir + "/scripts/super-watch.py"]
        stdout: SplitParser {
            onRead: line => root.superChanged(line === "down")
        }
        onExited: superRestart.start()
    }

    // Keep it alive if it ever dies.
    Timer {
        id: superRestart
        interval: 1000
        onTriggered: superWatch.running = true
    }

    // Instant toggles; they never grab the keyboard or change the mode.
    function toggle(name) {
        switch (name) {
        case "dnd":
            Notifications.dnd = !Notifications.dnd;
            break;
        case "caffeine":
            Caffeine.toggle();
            break;
        case "wifi":
            Networking.wifiEnabled = !Networking.wifiEnabled;
            break;
        case "bt":
            if (BluetoothService.adapter)
                BluetoothService.adapter.enabled = !BluetoothService.adapter.enabled;
            break;
        }
    }

    // The wheel opens as a strip under the peek and takes the keyboard.
    function wheel() {
        OverlayState.openWheel();
        wallpaperWheel.show();
    }

    function lock() {
        LockMorph.start();      // reads whether the overlay is open: call first
        OverlayState.close();   // tiles fade 200ms alongside the morph
    }

    component Shortcut: GlobalShortcut {
        appid: "quickshell"
    }

    // Latch tiles (keyboard grab; stay open after Super is released).
    Shortcut { name: "launcher"; onPressed: OverlayState.jump("launcher") }
    Shortcut { name: "clipboard"; onPressed: OverlayState.jump("clipboard") }
    Shortcut { name: "wifi"; onPressed: OverlayState.jump("wifi") }
    Shortcut { name: "bt"; onPressed: OverlayState.jump("bt") }
    Shortcut { name: "notifications"; onPressed: OverlayState.jump("notifications") }
    // Instant toggles (peek stays until Super is released).
    Shortcut { name: "toggle-dnd"; onPressed: root.toggle("dnd") }
    Shortcut { name: "toggle-caffeine"; onPressed: root.toggle("caffeine") }
    Shortcut { name: "toggle-wifi"; onPressed: root.toggle("wifi") }
    Shortcut { name: "toggle-bt"; onPressed: root.toggle("bt") }
    Shortcut { name: "wheel"; onPressed: root.wheel() }
    Shortcut { name: "lock"; onPressed: root.lock() }

    // Same actions over IPC, for scripts:
    //
    //   qs -p ~/.config/quickshell/shell.qml ipc call overlay jump launcher|clipboard|wifi|bt|notifications
    //   qs -p ~/.config/quickshell/shell.qml ipc call overlay toggle dnd|caffeine|wifi|bt
    //   qs -p ~/.config/quickshell/shell.qml ipc call overlay wheel|lock|close|status
    IpcHandler {
        target: "overlay"

        function jump(tile: string): void {
            OverlayState.jump(tile);
        }

        function close(): void {
            OverlayState.close();
        }

        function toggle(name: string): void {
            root.toggle(name);
        }

        function wheel(): void {
            root.wheel();
        }

        function lock(): void {
            root.lock();
        }

        function status(): string {
            return OverlayState.mode + " " + OverlayState.tile;
        }
    }

    // The lock screen, for hypridle. Deliberately no `unlock`: a lock screen
    // with an IPC call that opens it is one anything running as this user
    // can open.
    //
    //   quickshell -p ~/.config/quickshell/shell.qml ipc call lock lock|status
    //   quickshell -p ~/.config/quickshell/shell.qml ipc call lock display true|false
    IpcHandler {
        target: "lock"

        function lock(): void {
            LockMorph.start();      // falls back to Lock.lock() after 800ms
        }

        function status(): string {
            return Lock.locked ? "locked" : "unlocked";
        }

        // hypridle's dpms off/on: pauses the lock's video wallpaper while
        // the display is dark.
        function display(on: bool): void {
            Lock.displayOff = !on;
        }
    }

    // Brightness keys change the backlight outside the shell; they poke this
    // so the OSD shows straight away instead of on the next poll.
    IpcHandler {
        target: "osd"

        function brightness(): void {
            Brightness.refresh();
        }
    }

    // ─── surfaces ────────────────────────────────────────────────────

    Toasts {}

    // Volume / brightness level, on change.
    Osd {}

    // Screen recording (scripts/record.sh, alt+R / alt+shift+R).
    RecordPill {}

    // Super+Y (global shortcut `wheel`).
    WallpaperWheel {
        id: wallpaperWheel
    }

    // Video wallpaper plays only on an empty workspace.
    WallpaperPause {}

    Overlay {}

    // No toasts while the notifications tile is latched.
    Binding {
        target: Notifications
        property: "listOpen"
        value: OverlayState.latched && OverlayState.tile === "notifications"
    }

    // Keybind + hypridle lock; in-process so there's no gap on lock.
    LockScreen {}
}

#!/usr/bin/env bash
#
# Swap the desktop wallpaper (image, gif or video), preserving the choice on
# reboot. mpvpaper draws it; one instance for every output, swapped in place
# over its IPC socket.
# Usage: set-wallpaper.sh ~/Pictures/Walls/clouds.jpg
#        set-wallpaper.sh --preview <file>  (show only, not saved; the wheel)
#        set-wallpaper.sh --start           (login: bring back the saved one)

set -euo pipefail

state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/supershell-wallpaper
state=$state_dir/current
sock=${XDG_RUNTIME_DIR:-/tmp}/mpvpaper.sock
fallback=$HOME/Pictures/Walls/kana2.png

mpv_ipc() {
    printf '%s\n' "$1" | socat - "$sock" 2>/dev/null
}

# Paused while the workspace has windows (wallpaper/WallpaperPause.qml), and by frame callbacks
# when nothing of it is on screen at all. panscan crops to fill, like cover.
start_mpvpaper() {
    pkill -f '^[^ ]*mpvpaper ' 2>/dev/null || true
    rm -f "$sock"
    setsid -f mpvpaper -p \
        -o "no-audio loop-file=inf image-display-duration=inf panscan=1.0 hwdec=auto-safe input-ipc-server=$sock" \
        '*' "$1" >/dev/null 2>&1 </dev/null
}

if [ "${1:-}" = "--start" ]; then
    wallpaper=$(cat "$state" 2>/dev/null || true)
    [ -f "$wallpaper" ] || wallpaper=$fallback
    start_mpvpaper "$wallpaper"
    exit 0
fi

wallpaper=${1:-}
[ "$wallpaper" = "--preview" ] && wallpaper=${2:-}

if [ -z "$wallpaper" ]; then
    echo "usage: set-wallpaper.sh <file> | --preview <file> | --start" >&2
    exit 2
fi

if [ ! -f "$wallpaper" ]; then
    echo "no such wallpaper: $wallpaper" >&2
    exit 1
fi

# Swapped in the running instance when there is one: no gap, no flash of the
# compositor's own background between two processes. Skipped when it already
# shows that file (the wheel previews it before applying), so it doesn't restart.
show() {
    if pgrep -f '^[^ ]*mpvpaper ' >/dev/null && [ -S "$sock" ]; then
        playing=$(mpv_ipc '{"command":["get_property","path"]}' | jq -r '.data // empty' 2>/dev/null || true)
        [ "$playing" = "$1" ] && return 0
        mpv_ipc "$(jq -cn --arg f "$1" '{command: ["loadfile", $f, "replace"]}')" | grep -q '"error":"success"' && return 0
    fi
    start_mpvpaper "$1"
}

if [ "$1" = "--preview" ]; then
    show "$wallpaper"
    exit 0
fi

show "$wallpaper"

# Persisted for --start. Truncated in place so the Wallpapers watch sees a
# change rather than a delete.
mkdir -p "$state_dir"
printf '%s\n' "$wallpaper" >"$state"

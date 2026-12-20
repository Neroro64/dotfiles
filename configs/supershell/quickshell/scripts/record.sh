#!/usr/bin/env bash
# Screen recording via gpu-screen-recorder (hardware encode, Wayland portal-free).
#
#   record.sh full     focused monitor   (alt+R)
#   record.sh region   slurp a region    (alt+shift+R)
#   record.sh stop
#
# Either mode stops a running recording, tracked or not; a press while a start
# is still arming does nothing. Quickshell shows the indicator; this pokes it
# over IPC on start/stop, and it reads $STATE on startup.

set -u
STATE="${XDG_RUNTIME_DIR:-/tmp}/qs-record"
DIR="$HOME/Videos/Recordings"

ipc() { quickshell -p "$HOME/.config/quickshell/shell.qml" ipc call record "$@" >/dev/null 2>&1 || true; }

# Every recorder of this user, not just the tracked one, so none can outlive
# its entry in $STATE and keep recording with no key left to stop it. Matched
# on argv[0]: comm is cut to 15 characters, which -x needs in full.
recorders=$(pgrep -u "$UID" -f '^([^ ]*/)?gpu-screen-recorder( |$)' | tr '\n' ' ')
if [ -n "$recorders" ]; then
    kill -INT $recorders   # SIGINT = finish + write the file
    exit 0
fi
[ "${1:-full}" = stop ] && exit 0

pkill -x slurp && exit 0   # second press while picking = cancel

# One recorder at a time. The lock lives as long as this script and then the
# wrapper below (the recorder itself doesn't inherit it), so a second press
# inside the arming delay can't start another; a dead holder frees it.
exec 9>"$STATE.lock"
flock -n 9 || exit 0

case "${1:-full}" in
region)
    geom=$(slurp -f "%wx%h+%x+%y") || exit 0
    target=(-w region -region "$geom")
    ;;
*)
    mon=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')
    target=(-w "${mon:-screen}")
    ;;
esac

mkdir -p "$DIR"
out="$DIR/$(date +%Y-%m-%d_%H-%M-%S).mp4"
# The indicator flashes, then gets out of the way before capture starts
# (a layer surface can't be excluded from the capture).
ipc arm
sleep 0.8
start=$(date +%s)
ipc started "$out" "$start"

# state file: <file> <start epoch> <recorder pid>
setsid -f bash -c '
    gpu-screen-recorder "${@:5}" -f 60 -q very_high -c mp4 -a default_output -cursor yes -o "$1" \
        2> "${XDG_RUNTIME_DIR:-/tmp}/qs-record.log" 9>&- &
    printf "%s\n%s\n%s\n" "$1" "$2" "$!" > "$3"
    wait $!
    rc=$?
    rm -f "$3"
    quickshell -p "$4" ipc call record stopped "$1" "$rc" >/dev/null 2>&1
' _ "$out" "$start" "$STATE" "$HOME/.config/quickshell/shell.qml" "${target[@]}"

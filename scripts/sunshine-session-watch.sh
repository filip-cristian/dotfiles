#!/bin/bash
# Watches Sunshine's log for client connect/disconnect events and runs the
# matching session hook.
#
# Sunshine's global_prep_cmd only runs when an app is launched or quit. When
# Moonlight pauses/disconnects and later resumes the same session, neither the
# Do nor the Undo command runs: without this watcher the desktop stays on
# HEADLESS after a pause (the monitor never gets its apps back), and a
# reconnect does not hand the desktop back to the tablet. Following the live
# log covers every connect/disconnect cycle, while the prep_cmd hooks still
# handle the initial app launch/quit.

set -uo pipefail

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
PIDFILE="$RUNTIME/sunshine-session-watch.pid"
LOG="${SUNSHINE_SESSION_LOG:-$HOME/.local/share/sunshine-headless.log}"
CONNECT="${SUNSHINE_CONNECT_CMD:-$HOME/.local/bin/sunshine-connect.sh}"
DISCONNECT="${SUNSHINE_DISCONNECT_CMD:-$HOME/.local/bin/sunshine-disconnect.sh}"

if [ -s "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null; then
    exit 0
fi
echo $$ > "$PIDFILE"
trap 'rm -f "$PIDFILE"' EXIT
trap 'exit 0' INT TERM

while [ ! -f "$LOG" ]; do
    sleep 1
done

# Tail from the end: earlier sessions in the log must not be replayed. The
# outer loop restarts tail if the log is rotated or tail dies.
while :; do
    tail -n 0 -F "$LOG" 2>/dev/null | while IFS= read -r line; do
        case "$line" in
            *"Info: CLIENT CONNECTED"*)
                [ -x "$CONNECT" ] && "$CONNECT" >>"$LOG" 2>&1
                ;;
            *"Info: CLIENT DISCONNECTED"*)
                [ -x "$DISCONNECT" ] && "$DISCONNECT" >>"$LOG" 2>&1
                ;;
        esac
    done
    sleep 1
done

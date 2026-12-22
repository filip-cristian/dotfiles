#!/bin/bash
# Supervises Sunshine for the lifetime of the Hyprland session.
#
# Sunshine can abort on disconnect -- e.g. its PulseAudio thread (audio::pulseaud)
# aborts inside pa_mainloop_poll while restoring the default sink when the
# network drops. Without a supervisor the process stays dead, the Moonlight
# ports close, and no reconnect can succeed until the session is restarted.
#
# On exit this script also finishes the cleanup the disconnect hook may have
# missed (resume hypridle, hand the desktop back to the physical monitor) and
# starts Sunshine again. HEADLESS is only recreated when it is actually gone;
# a normal crash restart reuses the existing output so workspaces aren't moved.

set -uo pipefail

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
PIDFILE="$RUNTIME/sunshine-supervise.pid"
LOG="$HOME/.local/share/sunshine-headless.log"
CONF="$HOME/.config/sunshine/sunshine.conf"
HANDOFF="$HOME/.local/bin/handoff.sh"
START="$HOME/.local/bin/sunshine-start.sh"

mkdir -p "$(dirname "$LOG")"

if [ -s "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null; then
    exit 0
fi
echo $$ > "$PIDFILE"

child=""

cleanup() {
    [ -n "$child" ] && kill "$child" 2>/dev/null
    rm -f "$PIDFILE"
}
trap cleanup EXIT INT TERM

headless_monitor() {
    hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    monitors = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for m in monitors:
    name = m.get("name", "")
    if "HEADLESS" in name:
        print(name)
        break
' 2>/dev/null
}

recover_session() {
    # Resume hypridle in case Sunshine died before the undo hook could run.
    pkill -CONT -x hypridle 2>/dev/null
    # Return workspaces/cursor from HEADLESS to the physical monitor.
    if [ -x "$HANDOFF" ]; then
        "$HANDOFF" to-physical >> "$LOG" 2>&1
    fi
}

start_child() {
    local headless
    headless=$(headless_monitor)
    if [ -n "$headless" ]; then
        # Reuse the existing output; keep sunshine.conf pointing at it.
        if [ -f "$CONF" ]; then
            sed -i "s/^output_name *=.*/output_name = $headless/" "$CONF"
        fi
        sunshine >> "$LOG" 2>&1 < /dev/null &
    else
        # Fresh session (or Hyprland tore HEADLESS down): create it first.
        "$START" >> "$LOG" 2>&1 < /dev/null &
    fi
    child=$!
}

while :; do
    start_child
    wait "$child"
    rc=$?
    log_msg="$(date -Iseconds) sunshine exited (status $rc); recovering"
    printf '%s\n' "$log_msg" >> "$LOG" 2>/dev/null
    recover_session
    sleep 1
done

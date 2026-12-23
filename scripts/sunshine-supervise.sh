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

restore_power_profile() {
    local state_file="$RUNTIME/sunshine-power-profile" saved
    if command -v powerprofilesctl >/dev/null 2>&1 && [ -s "$state_file" ]; then
        saved=$(cat "$state_file" 2>/dev/null)
        [ -n "$saved" ] && powerprofilesctl set "$saved" >/dev/null 2>&1 || true
        rm -f "$state_file"
    fi
}

restore_gpu_dpm() {
    local state_file="$RUNTIME/sunshine-gpu-dpm" saved gpu_dpm
    [ -s "$state_file" ] || return 0
    saved=$(cat "$state_file" 2>/dev/null)
    if [ -n "$saved" ]; then
        for gpu_dpm in /sys/class/drm/card*/device/power_dpm_force_performance_level; do
            [ -w "$gpu_dpm" ] || continue
            echo "$saved" > "$gpu_dpm" 2>/dev/null || true
        done
    fi
    rm -f "$state_file"
}

cleanup() {
    [ -n "$child" ] && kill "$child" 2>/dev/null
    restore_power_profile
    restore_gpu_dpm
    rm -f "$PIDFILE"
}
trap cleanup EXIT
trap 'exit 0' INT TERM

# The supervisor outlives a Hyprland restart (e.g. after pkill hyprland), but
# its inherited HYPRLAND_INSTANCE_SIGNATURE points at the old session's dead
# socket. Re-resolve the live instance from the lock file before every hyprctl
# call, and note the signature so a changed session restarts Sunshine against
# a freshly created HEADLESS output instead of its dead Wayland connection.
refresh_hypr_env() {
    local dir pid sig display
    for dir in "$RUNTIME"/hypr/*; do
        [ -r "$dir/hyprland.lock" ] || continue
        pid=$(head -n 1 "$dir/hyprland.lock" 2>/dev/null)
        [ -n "$pid" ] || continue
        if [ -r "/proc/$pid/comm" ] && [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = "Hyprland" ]; then
            sig="${dir##*/}"
            export HYPRLAND_INSTANCE_SIGNATURE="$sig"
            display=$(sed -n '2p' "$dir/hyprland.lock" 2>/dev/null)
            [ -n "$display" ] && export WAYLAND_DISPLAY="$display"
            return 0
        fi
    done
    return 1
}

headless_monitor() {
    refresh_hypr_env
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
    # Resume hypridle and the power profile in case Sunshine died before the
    # undo hook could run.
    pkill -CONT -x hypridle 2>/dev/null
    restore_power_profile
    restore_gpu_dpm
    # Return workspaces/cursor from HEADLESS to the physical monitor.
    if [ -x "$HANDOFF" ]; then
        "$HANDOFF" to-physical >> "$LOG" 2>&1
    fi
}

start_child() {
    local headless
    refresh_hypr_env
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

refresh_hypr_env

while :; do
    start_child
    child_sig="${HYPRLAND_INSTANCE_SIGNATURE:-}"
    child_start=$(date +%s)
    # While Sunshine is alive, watch for a Hyprland restart or a vanished
    # HEADLESS output. Either leaves Sunshine bound to a dead/incorrect output,
    # so stop it and let the loop recreate HEADLESS and restart Sunshine.
    while kill -0 "$child" 2>/dev/null; do
        refresh_hypr_env
        now_sig="${HYPRLAND_INSTANCE_SIGNATURE:-}"
        if [ -n "$child_sig" ] && [ -n "$now_sig" ] && [ "$now_sig" != "$child_sig" ]; then
            printf '%s\n' "$(date -Iseconds) hyprland instance changed; restarting sunshine" >> "$LOG" 2>/dev/null
            kill "$child" 2>/dev/null; sleep 0.5; kill -9 "$child" 2>/dev/null
            break
        fi
        if [ $(( $(date +%s) - child_start )) -ge 5 ] && [ -z "$(headless_monitor)" ]; then
            printf '%s\n' "$(date -Iseconds) HEADLESS output vanished; restarting sunshine" >> "$LOG" 2>/dev/null
            kill "$child" 2>/dev/null; sleep 0.5; kill -9 "$child" 2>/dev/null
            break
        fi
        sleep 1
    done
    wait "$child" 2>/dev/null
    rc=$?
    log_msg="$(date -Iseconds) sunshine exited (status $rc); recovering"
    printf '%s\n' "$log_msg" >> "$LOG" 2>/dev/null
    recover_session
    sleep 1
done

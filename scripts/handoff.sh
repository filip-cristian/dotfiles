#!/bin/bash
# Hand the desktop's workspaces between the physical monitor and the HEADLESS
# display (the iPad's Sunshine target).
#
# The two displays are treated as one active desktop: whichever of them has
# focus owns the workspaces and their windows. Focusing the HEADLESS display
# moves the desktop's workspaces onto it (apps opened on the monitor show up on
# the iPad); focusing the physical monitor moves the HEADLESS workspaces
# (including workspace 11) back onto it, so apps opened on the iPad are visible
# and usable on the monitor. Only one output owns the workspaces at a time,
# which is also what keeps a workspace switch from stranding the cursor or the
# launcher on an offscreen / DPMS-dark output.
#
# The laptop panel (eDP-1) is never a handoff target while an external output
# is attached: it is the panel panel.sh keeps dark, not a place to move windows.
#
#   handoff.sh watch          background watcher: follow the focused display
#   handoff.sh to-headless    move the desktop onto the HEADLESS display
#   handoff.sh to-physical    move the HEADLESS workspaces onto the monitor
#   handoff.sh focus <ws>     focus workspace <ws> on the active display,
#                             moving it there first if it lives elsewhere
#   handoff.sh cycle next|prev
#                             cycle through the persistent and populated
#                             workspaces on the active display
#
# Every path ends with focus and the cursor on a lit output. Workspace rules are
# re-pinned to that output too, so a later `workspace N` keybind cannot pull a
# workspace (and the cursor) back to the other display.

set -uo pipefail

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
PIDFILE="$RUNTIME/handoff-watch.pid"
STATEFILE="$RUNTIME/handoff-active"
LOG="${HANDOFF_LOG:-$HOME/.cache/handoff.log}"
INTERNAL="eDP-1"

# Resolve the live Hyprland instance from its lock file. Long-lived helpers (the
# watcher, the Sunshine supervisor) survive a compositor restart, but their
# inherited HYPRLAND_INSTANCE_SIGNATURE then points at the dead socket and every
# hyprctl call fails. The lock file holds the running Hyprland PID and the
# Wayland display to use, so refresh it before talking to Hyprland.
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

lua_provider() {
    [ "$(hyprctl dispatch 'hl.dsp.no_op()' 2>/dev/null)" = "ok" ]
}

# Hide the cursor only while the HEADLESS (remote tablet) display is focused,
# so the physical monitor gets its pointer back whenever it is the active output.
cursor_invisible_sync() {
    local want="$1" cur
    cur=$(hyprctl getoption cursor:invisible 2>/dev/null | awk '/^bool:/{print $2; exit}')
    if [ "$want" = "1" ]; then
        [ "$cur" = "true" ] && return 0
        hyprctl keyword cursor:invisible true >/dev/null 2>&1 || true
        if lua_provider; then
            hyprctl eval 'hl.config({cursor = {invisible = true}})' >/dev/null 2>&1 || true
        fi
    else
        [ "$cur" = "false" ] && return 0
        hyprctl keyword cursor:invisible false >/dev/null 2>&1 || true
        if lua_provider; then
            hyprctl eval 'hl.config({cursor = {invisible = false}})' >/dev/null 2>&1 || true
        fi
    fi
}

monitors_json() {
    hyprctl monitors -j 2>/dev/null || echo '[]'
}

workspaces_json() {
    hyprctl workspaces -j 2>/dev/null || echo '[]'
}

# Name of the HEADLESS output, empty when Sunshine has not created one.
headless_monitor() {
    monitors_json | python3 -c '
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
'
}

# The physical output that should own the desktop. Prefer an external output:
# a focused one, then a lit one, then any attached one; eDP-1 is only used when
# no external is attached at all (otherwise the workspace would land on the
# dark panel).
physical_monitor() {
    monitors_json | python3 -c '
import json, sys
try:
    monitors = json.load(sys.stdin)
except Exception:
    sys.exit(0)
phys = [m for m in monitors if "HEADLESS" not in m.get("name", "")]
if not phys:
    sys.exit(0)
focused = [m for m in phys if m.get("focused")]
ext = [m for m in phys if m.get("name") != sys.argv[1]]
lit_ext = [m for m in ext if m.get("dpmsStatus", 1)]
pools = [
    [m for m in focused if m.get("name") != sys.argv[1]],
    lit_ext,
    ext,
    focused,
    phys,
]
for pool in pools:
    if pool:
        print(pool[0]["name"])
        break
' "$INTERNAL"
}

# The output that currently owns the desktop: HEADLESS when it is focused,
# otherwise the physical monitor.
active_target() {
    local focused
    focused=$(monitors_json | python3 -c '
import json, sys
try:
    monitors = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for m in monitors:
    if m.get("focused"):
        print(m.get("name", ""))
        break
')
    case "$focused" in
        *HEADLESS*) printf '%s\n' "$focused" ;;
        *) physical_monitor ;;
    esac
}

focused_monitor() {
    monitors_json | python3 -c '
import json, sys
try:
    monitors = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for m in monitors:
    if m.get("focused"):
        print(m.get("name", ""))
        break
'
}

focused_workspace() {
    monitors_json | python3 -c '
import json, sys
try:
    monitors = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for m in monitors:
    if m.get("focused"):
        print((m.get("activeWorkspace") or {}).get("id", ""))
        break
'
}

ensure_lit() {
    local target="$1"
    case "$target" in
        "") return 0 ;;
        *HEADLESS*)
            if lua_provider; then
                hyprctl dispatch "hl.dsp.dpms({action=\"enable\", monitor=\"$target\"})" >/dev/null 2>&1
            else
                hyprctl dispatch dpms on "$target" >/dev/null 2>&1
            fi
            ;;
        "$INTERNAL")
            # Never auto-light the laptop panel: panel.sh owns that policy.
            ;;
        *)
            if lua_provider; then
                hyprctl dispatch "hl.dsp.dpms({action=\"enable\", monitor=\"$target\"})" >/dev/null 2>&1
            else
                hyprctl dispatch dpms on "$target" >/dev/null 2>&1
            fi
            ;;
    esac
}

pin_workspace() {
    local ws="$1" target="$2"
    [ -n "$target" ] || return 0
    if lua_provider; then
        if [ "$ws" = "11" ]; then
            hyprctl eval "hl.workspace_rule({workspace=\"11\", monitor=\"$target\", persistent=true, layout=\"dwindle\"})" >/dev/null 2>&1
        else
            local persistent=false
            [ "$ws" -le 5 ] 2>/dev/null && persistent=true
            hyprctl eval "hl.workspace_rule({workspace=\"$ws\", monitor=\"$target\", persistent=$persistent})" >/dev/null 2>&1
        fi
    else
        local persistent=false
        [ "$ws" -le 5 ] 2>/dev/null && persistent=true
        hyprctl keyword workspace "$ws, monitor:$target, persistent:$persistent" >/dev/null 2>&1
    fi
}

# Pin every managed workspace (1-10 desktop + 11 remote) to the target so a
# later workspace keybind creates/switches them on the active display.
pin_workspaces() {
    local target="$1" ws
    [ -n "$target" ] || return 0
    for ws in 1 2 3 4 5 6 7 8 9 10 11; do
        pin_workspace "$ws" "$target"
    done
}

move_workspace() {
    local ws="$1" target="$2"
    if lua_provider; then
        hyprctl dispatch "hl.dsp.workspace.move({ workspace=\"$ws\", monitor=\"$target\" })" >/dev/null 2>&1
    else
        hyprctl dispatch moveworkspacetomonitor "$ws" "$target" >/dev/null 2>&1
    fi
}

# Move workspaces living on any other output to the target. With $2=1 also move
# the persistent/managed empty workspaces (1-11), so pressing the workspace keys
# on the newly active display finds the same set; with $2=0 only workspaces that
# actually hold windows move, which is what the watcher reconciles continuously
# without chasing the empty default workspace each output creates.
move_workspaces_to() {
    local target="$1" include_empty="${2:-0}" ids id
    [ -n "$target" ] || return 0
    ids=$(workspaces_json | python3 -c '
import json, sys
target, include_empty = sys.argv[1], sys.argv[2] == "1"
try:
    workspaces = json.load(sys.stdin)
except Exception:
    sys.exit(0)
seen = set()
for w in workspaces:
    wid = w.get("id", 0)
    if wid <= 0 or wid in seen:
        continue
    if w.get("monitor") == target:
        continue
    windows = w.get("windows", 0) or 0
    managed = include_empty and 1 <= wid <= 11
    if windows > 0 or managed:
        seen.add(wid)
        print(wid)
' "$target" "$include_empty")
    [ -n "$ids" ] || return 0
    for id in $ids; do
        move_workspace "$id" "$target"
    done
}

focus_on() {
    local ws="$1" target="$2"
    [ -n "$target" ] || return 0
    if [ -n "$ws" ]; then
        local ok
        ok=$(workspaces_json | python3 -c '
import json, sys
wid, target = int(sys.argv[1]), sys.argv[2]
try:
    workspaces = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for w in workspaces:
    if w.get("id") == wid and w.get("monitor") == target:
        print(1)
        break
' "$ws" "$target")
        if [ "$ok" = "1" ]; then
            if lua_provider; then
                hyprctl dispatch "hl.dsp.focus({workspace=\"$ws\"})" >/dev/null 2>&1
            else
                hyprctl dispatch workspace "$ws" >/dev/null 2>&1
            fi
        fi
    fi
    if lua_provider; then
        hyprctl dispatch "hl.dsp.focus({monitor=\"$target\"})" >/dev/null 2>&1
    else
        hyprctl dispatch focusmonitor "$target" >/dev/null 2>&1
    fi
}

workspace_monitor() {
    local ws="$1"
    workspaces_json | python3 -c '
import json, sys
wid = int(sys.argv[1])
try:
    workspaces = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for w in workspaces:
    if w.get("id") == wid:
        print(w.get("monitor", ""))
        break
' "$ws"
}

record_state() {
    local target="$1" ws="${2:-}"
    mkdir -p "$(dirname "$STATEFILE")" 2>/dev/null
    printf '%s|%s\n' "$target" "$ws" > "$STATEFILE" 2>/dev/null
}

read_state_target() {
    [ -r "$STATEFILE" ] || { printf '\n'; return 0; }
    cut -d'|' -f1 "$STATEFILE" 2>/dev/null
}

read_state_workspace() {
    [ -r "$STATEFILE" ] || { printf '\n'; return 0; }
    cut -d'|' -f2 "$STATEFILE" 2>/dev/null
}

log() {
    mkdir -p "$(dirname "$LOG")" 2>/dev/null
    printf '%s %s\n' "$(date -Iseconds)" "$*" >> "$LOG" 2>/dev/null
}

apply_handoff() {
    local target="$1" prev_ws="${2:-}"
    [ -n "$target" ] || return 0
    ensure_lit "$target"
    case "$target" in
        *HEADLESS*) cursor_invisible_sync 1 ;;
        *)          cursor_invisible_sync 0 ;;
    esac
    pin_workspaces "$target"
    move_workspaces_to "$target" 1
    focus_on "$prev_ws" "$target"
    record_state "$target" "$(focused_workspace)"
    log "handoff -> $target (workspace ${prev_ws:-none})"
}

# Workspace of the most recently focused mapped window. Used when handing off
# for a Sunshine connect/disconnect so the apps stay in front: if the focused
# output is sitting on an empty workspace (the default workspace a fresh
# session lands on, or a workspace picked on the bar), returning to
# `focused_workspace` shows a bare desktop and the apps look lost.
last_app_workspace() {
    hyprctl clients -j 2>/dev/null | python3 -c '
import json, sys
try:
    clients = json.load(sys.stdin)
except Exception:
    sys.exit(0)
best = None
for c in clients:
    if not c.get("mapped", True) or c.get("hidden"):
        continue
    wid = (c.get("workspace") or {}).get("id", 0)
    if not isinstance(wid, int) or wid <= 0:
        continue
    fh = c.get("focusHistoryID", 999999)
    if fh is None or fh < 0:
        fh = 999999
    key = (fh, c.get("pid", 0))
    if best is None or key < best[0]:
        best = (key, wid)
if best:
    print(best[1])
' 2>/dev/null
}

cmd_to_headless() {
    local target prev_ws
    target=$(headless_monitor)
    [ -n "$target" ] || return 0
    prev_ws=$(last_app_workspace)
    [ -n "$prev_ws" ] || prev_ws=$(focused_workspace)
    apply_handoff "$target" "$prev_ws"
}

cmd_to_physical() {
    local target prev_ws
    target=$(physical_monitor)
    [ -n "$target" ] || return 0
    prev_ws=$(last_app_workspace)
    [ -n "$prev_ws" ] || prev_ws=$(focused_workspace)
    apply_handoff "$target" "$prev_ws"
}

# Restore the display/workspace recorded in the state file. Used after a config
# reload: Hyprland re-applies monitor rules and can reset focus to the physical
# monitor, which must not be confused with the user switching displays while a
# tablet stream is active. If the state says HEADLESS but the output is not
# there (e.g. early startup before Sunshine creates it), do nothing.
cmd_restore() {
    local state_target state_ws target
    state_target=$(read_state_target)
    state_ws=$(read_state_workspace)
    [ -n "$state_target" ] || return 0
    case "$state_target" in
        *HEADLESS*)
            target=$(headless_monitor)
            [ -n "$target" ] || return 0
            ;;
        *)
            target=$(physical_monitor)
            [ -n "$target" ] || return 0
            ;;
    esac
    [ -n "$state_ws" ] || state_ws=$(last_app_workspace)
    apply_handoff "$target" "$state_ws"
}

# Called from the config.reloaded hook. Record a guard timestamp so the watcher
# ignores the reload's focus reset while this restore runs, then restore.
cmd_reload() {
    mkdir -p "$RUNTIME" 2>/dev/null
    date +%s%N > "$RUNTIME/handoff-reload-guard" 2>/dev/null
    cmd_restore
}

cmd_focus() {
    local ws="${1:?usage: $0 focus <workspace>}"
    local target cur
    target=$(active_target)
    [ -n "$target" ] || return 0
    ensure_lit "$target"
    pin_workspace "$ws" "$target"
    cur=$(workspace_monitor "$ws")
    if [ -n "$cur" ] && [ "$cur" != "$target" ]; then
        move_workspace "$ws" "$target"
        if lua_provider; then
            hyprctl dispatch "hl.dsp.focus({workspace=\"$ws\"})" >/dev/null 2>&1
        else
            hyprctl dispatch workspace "$ws" >/dev/null 2>&1
        fi
        if lua_provider; then
            hyprctl dispatch "hl.dsp.focus({monitor=\"$target\"})" >/dev/null 2>&1
        else
            hyprctl dispatch focusmonitor "$target" >/dev/null 2>&1
        fi
    else
        # A workspace that does not exist yet is created on the focused output,
        # so make sure the lit target (not the dark panel) is focused first.
        if lua_provider; then
            hyprctl dispatch "hl.dsp.focus({monitor=\"$target\"})" >/dev/null 2>&1
            hyprctl dispatch "hl.dsp.focus({workspace=\"$ws\"})" >/dev/null 2>&1
        else
            hyprctl dispatch focusmonitor "$target" >/dev/null 2>&1
            hyprctl dispatch workspace "$ws" >/dev/null 2>&1
        fi
    fi
    record_state "$target" "$ws"
}

# Focus the next/previous workspace on the active display. The cycle covers the
# persistent desktop workspaces (1-5), the remote workspace (11) and any other
# workspace that currently holds windows, so apps parked on a non-persistent
# workspace (e.g. the default workspace a fresh session starts on) remain
# reachable by scrolling the bar. Like focus, it moves the chosen workspace to
# the active display first.
cmd_cycle() {
    local dir="${1:-next}" target current pick
    target=$(active_target)
    [ -n "$target" ] || return 0
    ensure_lit "$target"
    current=$(focused_workspace)
    pick=$(workspaces_json | python3 -c '
import json, sys
direction = 1 if sys.argv[1] in ("+1", "next", "down", "1") else -1
try:
    workspaces = json.load(sys.stdin)
except Exception:
    sys.exit(0)
raw = sys.argv[2]
current = int(raw) if raw.lstrip("-").isdigit() else 0
ids = set()
for w in workspaces:
    wid = w.get("id", 0)
    if wid <= 0:
        continue
    if wid in (1, 2, 3, 4, 5, 11) or (w.get("windows", 0) or 0) > 0:
        ids.add(wid)
if current > 0:
    ids.add(current)
ordered = sorted(ids)
if not ordered:
    sys.exit(0)
if current in ordered:
    idx = ordered.index(current)
else:
    idx = -1 if direction > 0 else 0
print(ordered[(idx + direction) % len(ordered)])
' "$dir" "$current")
    [ -n "$pick" ] || return 0
    cmd_focus "$pick"
}

reload_recent() {
    local guard="$RUNTIME/handoff-reload-guard" now g
    [ -r "$guard" ] || return 1
    now=$(date +%s%N 2>/dev/null || echo 0)
    g=$(cat "$guard" 2>/dev/null || echo 0)
    [ "$now" != "0" ] && [ "$g" != "0" ] && [ $((now - g)) -lt 3000000000 ]
}

cmd_watch() {
    if [ -s "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null; then
        exit 0
    fi
    echo $$ > "$PIDFILE"
    trap 'rm -f "$PIDFILE"' EXIT
    trap 'exit 0' INT TERM

    local candidate="" candidate_since=0 now target focused prev_ws applied
    local last_sig=""
    while :; do
        command -v hyprctl >/dev/null 2>&1 || { sleep 2; continue; }
        refresh_hypr_env
        focused=$(focused_monitor)
        if [ -z "$focused" ]; then
            sleep 1
            continue
        fi

        target=$(active_target)
        [ -n "$target" ] || { sleep 1; continue; }
        case "$focused" in
            *HEADLESS*) cursor_invisible_sync 1 ;;
            *)          cursor_invisible_sync 0 ;;
        esac
        if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ "${HYPRLAND_INSTANCE_SIGNATURE:-}" != "$last_sig" ]; then
            if [ -n "$last_sig" ]; then
                # Hyprland was restarted: the compositor lost every runtime
                # workspace pin and the state file describes the dead session.
                rm -f "$STATEFILE" 2>/dev/null
            fi
            last_sig="${HYPRLAND_INSTANCE_SIGNATURE:-}"
            pin_workspaces "$target"
        fi
        applied=$(read_state_target)
        now=$(date +%s%N 2>/dev/null || echo 0)

        if [ "$target" != "$applied" ]; then
            if reload_recent; then
                # A config reload re-applies monitor rules and can reset focus
                # to the physical monitor. That is not the user switching
                # displays; keep the recorded target (HEADLESS while the
                # tablet is streaming) so a config edit cannot strand the
                # session on an empty output.
                cmd_restore
                candidate=""
            elif [ "$target" != "$candidate" ]; then
                candidate="$target"
                candidate_since="$now"
            elif [ "$candidate_since" != "0" ] && [ $((now - candidate_since)) -ge 500000000 ]; then
                prev_ws=$(read_state_workspace)
                # On the very first run there is no prior workspace to hand
                # over; just focus the target display.
                [ -n "$applied" ] || prev_ws=""
                apply_handoff "$candidate" "$prev_ws"
                candidate=""
            fi
        else
            candidate=""
            # Reconcile anything with windows that appeared on the inactive
            # output (e.g. a window sent there by a stale rule or an app).
            move_workspaces_to "$target" 0
            record_state "$target" "$(focused_workspace)"
        fi
        sleep 0.5
    done
}

refresh_hypr_env

case "${1:-watch}" in
    watch)       cmd_watch ;;
    to-headless) cmd_to_headless ;;
    to-physical) cmd_to_physical ;;
    restore)     cmd_restore ;;
    reload)      cmd_reload ;;
    focus)       shift; cmd_focus "$@" ;;
    cycle)       shift; cmd_cycle "${1:-next}" ;;
    status)
        printf 'focused: %s\n' "$(focused_monitor)"
        printf 'target: %s\n' "$(active_target)"
        printf 'physical: %s\n' "$(physical_monitor)"
        printf 'headless: %s\n' "$(headless_monitor)"
        printf 'state: %s\n' "$(cat "$STATEFILE" 2>/dev/null)"
        ;;
    *)
        echo "usage: $0 [watch|to-headless|to-physical|restore|reload|focus <ws>|cycle next|prev|status]" >&2
        exit 2
        ;;
esac

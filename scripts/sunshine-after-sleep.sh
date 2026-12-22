#!/bin/bash
# Runs from hypridle's after_sleep_cmd. Recovers display state so a Moonlight
# client connecting right after S3 resume sees real frames, not a black screen.

LOG="$HOME/.local/share/sunshine-headless.log"

mkdir -p "$(dirname "$LOG")"

# Give Hyprland a beat to finish reattaching outputs after resume.
sleep 1

# Detect Hyprland config provider
HYPR_CONF_PROVIDER=legacy
if [ "$(hyprctl dispatch 'hl.dsp.no_op()')" = "ok" ] ; then
    HYPR_CONF_PROVIDER=lua
fi

# Detect the physical monitor to wake: prefer the lit external output (DP-1),
# never the laptop panel (eDP-1) that panel.sh keeps dark while docked.
PHYSICAL=$(hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    monitors = json.load(sys.stdin)
except Exception:
    sys.exit(0)
phys = [m for m in monitors if "HEADLESS" not in m.get("name", "")]
if not phys:
    sys.exit(0)
ext = [m for m in phys if m.get("name") != "eDP-1"]
lit_ext = [m for m in ext if m.get("dpmsStatus", 1)]
focused_ext = [m for m in ext if m.get("focused")]
for pool in (focused_ext, lit_ext, ext, phys):
    if pool:
        print(pool[0]["name"])
        break
' 2>/dev/null)
PHYSICAL="${PHYSICAL:-DP-1}"

dpms_enable() {
    local mon="$1"
    [ -n "$mon" ] || return 0
    if [ "$HYPR_CONF_PROVIDER" = "lua" ] ; then
        hyprctl dispatch "hl.dsp.dpms({ action = \"enable\", monitor = \"$mon\" })" >> "$LOG" 2>&1
    else
        hyprctl dispatch dpms on "$mon" >> "$LOG" 2>&1
    fi
}

# 1. Wake the physical monitor (never eDP-1: panel.sh owns that policy).
dpms_enable "$PHYSICAL"

# 2. Locate the persistent HEADLESS monitor. If missing, nothing else to do
#    here: sunshine-connect.sh's self-heal path will recreate it on next
#    client connect.
HEADLESS=$(hyprctl monitors -j 2>/dev/null | python3 -c \
    "import sys,json; ms=[m['name'] for m in json.load(sys.stdin) if 'HEADLESS' in m['name']]; print(ms[0] if ms else '')")

if [ -z "$HEADLESS" ]; then
    echo "$(date -Iseconds) after_sleep: no HEADLESS present (connect.sh will recreate)" >> "$LOG"
    exit 0
fi

dpms_enable "$HEADLESS"

# 3. Repaint kick — bounce focus onto HEADLESS and back to physical monitor.
#    handoff.sh's watcher debounces focus changes, so this short bounce does not
#    migrate workspaces; it just makes Hyprland commit a frame to HEADLESS.
if [ "$HYPR_CONF_PROVIDER" = "lua" ] ; then
    hyprctl dispatch "hl.dsp.focus({ monitor=\"$HEADLESS\"})" >> "$LOG" 2>&1
    sleep 0.2
    hyprctl dispatch "hl.dsp.focus({ monitor=\"$PHYSICAL\"})" >> "$LOG" 2>&1
else
    hyprctl dispatch focusmonitor "$HEADLESS" >> "$LOG" 2>&1
    sleep 0.2
    hyprctl dispatch focusmonitor "$PHYSICAL" >> "$LOG" 2>&1
fi

echo "$(date -Iseconds) after_sleep: woke $PHYSICAL + $HEADLESS and repaint kick (Physical: $PHYSICAL)" >> "$LOG"

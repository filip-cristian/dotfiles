#!/bin/bash
# Creates a persistent virtual HEADLESS display and launches Sunshine.
#
# Sunshine (wlr-capture backend) reads output_name once at process startup and
# caches it — SIGHUP and HTTP API reloads do not refresh the cached value.
# So the HEADLESS monitor must exist AND its name must be written to
# sunshine.conf BEFORE we exec sunshine. Once Sunshine is up the monitor
# stays alive for the lifetime of the session, and handoff.sh moves workspaces
# in and out of it as the active display changes.
#
# Workspaces are not pinned to HEADLESS here: handoff.sh owns workspace
# placement and keeps the desktop on whichever display is active (the physical
# monitor at startup, HEADLESS while the iPad is being used).

LOG="$HOME/.local/share/sunshine-headless.log"
CONF="$HOME/.config/sunshine/sunshine.conf"

mkdir -p "$(dirname "$LOG")" "$(dirname "$CONF")"

# Detect Hyprland config provider
HYPR_CONF_PROVIDER=legacy
if [ "$(hyprctl dispatch 'hl.dsp.no_op()')" = "ok" ] ; then
    HYPR_CONF_PROVIDER=lua
fi

# --- Clean any HEADLESS leftovers from a previous Hyprland session ----------
while read -r name; do
    [ -n "$name" ] && hyprctl output remove "$name" >> "$LOG" 2>&1 && sleep 0.3
done < <(hyprctl monitors -j 2>/dev/null | python3 -c \
    "import sys,json; [print(m['name']) for m in json.load(sys.stdin) if 'HEADLESS' in m['name']]")

# --- Create the persistent HEADLESS monitor ---------------------------------
hyprctl output create headless >> "$LOG" 2>&1
sleep 0.8

HEADLESS=$(hyprctl monitors -j | python3 -c \
    "import sys,json; ms=[m['name'] for m in json.load(sys.stdin) if 'HEADLESS' in m['name']]; print(ms[0] if ms else '')")

if [ -z "$HEADLESS" ]; then
    echo "$(date -Iseconds) ERROR: failed to create headless monitor" >> "$LOG"
    exec sunshine
fi

echo "$(date -Iseconds) Headless created: $HEADLESS" >> "$LOG"

# 2732x2048@60 — the tablet's native mode at scale 1 (logical 2732x2048), placed far
# off-screen so it can't be reached with the mouse. Native mode keeps Moonlight's blit 1:1
# (any other mode gets rescaled on the client and looks soft); integer scale 1 keeps text on
# whole pixels with a smaller UI and no fractional scaling. Keep in sync with
# config/hypr/modules/monitors.lua and sunshine-connect.sh.
if [ "$HYPR_CONF_PROVIDER" = "lua" ] ; then
    hyprctl eval "hl.monitor({output=\"$HEADLESS\", mode=\"2732x2048@60.00\", position=\"9999x0\", scale=1})" >> "$LOG" 2>&1
else
    hyprctl keyword monitor "$HEADLESS,2732x2048@60,9999x0,1" >> "$LOG" 2>&1
fi
sleep 0.3

# --- Put workspaces on the active physical monitor --------------------------
# handoff.sh picks the lit external output (DP-1), never the dark laptop panel,
# and pins the managed workspaces there so nothing starts life on HEADLESS.
if [ -x "$HOME/.local/bin/handoff.sh" ]; then
    "$HOME/.local/bin/handoff.sh" to-physical >> "$LOG" 2>&1
fi

# --- Write the headless name into sunshine.conf BEFORE launching sunshine ---
# Sunshine reads output_name once and caches it for the process lifetime.
if [ -f "$CONF" ]; then
    sed -i "s/^output_name *=.*/output_name = $HEADLESS/" "$CONF"
fi

exec sunshine

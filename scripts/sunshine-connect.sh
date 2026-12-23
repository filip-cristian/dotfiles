#!/bin/bash
# Runs when a Moonlight/Artemis client connects (Sunshine global_prep_cmd "do").
#
# Responsibilities (in order):
#   1. Drop any active hyprlock via loginctl (NOT pkill — see history note).
#   2. Pause hypridle so the session won't lock/dim/suspend during remote use.
#   3. Switch to the performance power profile for the stream (autostart puts
#      the laptop in power-saver); remember the previous profile so disconnect
#      or a Sunshine crash restores it.
#   4. Recreate HEADLESS if it vanished (e.g. across S3 resume).
#   5. Hand the desktop's workspaces over to HEADLESS (handoff.sh), so the iPad
#      sees the apps that were open on the monitor. The physical monitor is left
#      usable instead of being DPMS-blanked: focusing it hands the workspaces
#      (and cursor) back, and focusing HEADLESS hands them to the iPad again.

LOG="$HOME/.local/share/sunshine-headless.log"
CONF="$HOME/.config/sunshine/sunshine.conf"
HANDOFF="$HOME/.local/bin/handoff.sh"

mkdir -p "$(dirname "$LOG")"

# Detect Hyprland config provider
HYPR_CONF_PROVIDER=legacy
if [ "$(hyprctl dispatch 'hl.dsp.no_op()')" = "ok" ] ; then
    HYPR_CONF_PROVIDER=lua
fi

# --- 1. unlock --------------------------------------------------------------
# Use the session-lock protocol path. SIGKILLing hyprlock would orphan
# Hyprland's ext-session-lock and strand the session on the recovery screen.
loginctl unlock-session 2>/dev/null

# --- 2. pause hypridle (SIGSTOP preserves state for SIGCONT in disconnect) --
pkill -STOP -x hypridle 2>/dev/null

# --- 3. performance power profile while streaming ---------------------------
# Save the current profile once (the pre-stream one), then switch to
# performance so the encoder and capture path run at full clocks. Disconnect
# and the supervisor restore the saved profile.
PWR_STATE="${XDG_RUNTIME_DIR:-/tmp}/sunshine-power-profile"
if command -v powerprofilesctl >/dev/null 2>&1; then
    if [ ! -s "$PWR_STATE" ]; then
        powerprofilesctl get 2>/dev/null > "$PWR_STATE" || rm -f "$PWR_STATE"
    fi
    powerprofilesctl set performance >/dev/null 2>&1 || true
fi

# --- 4. find the persistent HEADLESS, self-heal if it is gone ---------------
HEADLESS=$(hyprctl monitors -j | python3 -c \
    "import sys,json; ms=[m['name'] for m in json.load(sys.stdin) if 'HEADLESS' in m['name']]; print(ms[0] if ms else '')")

# Self-heal: if HEADLESS is missing (e.g. Hyprland tore it down across S3
# resume), recreate it AND restart sunshine so it re-reads output_name.
# The current sunshine process spawned us, so the restart runs detached via
# setsid+nohup. Client briefly sees disconnect, then can reconnect cleanly.
if [ -z "$HEADLESS" ]; then
    echo "$(date -Iseconds) WARNING: no HEADLESS on connect, self-healing" >> "$LOG"
    hyprctl output create headless >> "$LOG" 2>&1
    sleep 0.8
    HEADLESS=$(hyprctl monitors -j | python3 -c \
        "import sys,json; ms=[m['name'] for m in json.load(sys.stdin) if 'HEADLESS' in m['name']]; print(ms[0] if ms else '')")
    if [ -z "$HEADLESS" ]; then
        echo "$(date -Iseconds) ERROR: self-heal failed, could not create HEADLESS" >> "$LOG"
        exit 0
    fi
    if [ "$HYPR_CONF_PROVIDER" = "lua" ] ; then
        hyprctl eval "hl.monitor({output=\"$HEADLESS\", mode=\"2732x2048@60.00\", position=\"9999x0\", scale=2})" >> "$LOG" 2>&1
    else
        hyprctl keyword monitor "$HEADLESS,2732x2048@60,9999x0,2" >> "$LOG" 2>&1
    fi
    sed -i "s/^output_name *=.*/output_name = $HEADLESS/" "$CONF"
    if [ -x "$HANDOFF" ]; then
        "$HANDOFF" to-headless >> "$LOG" 2>&1
    fi
    echo "$(date -Iseconds) self-heal: recreated $HEADLESS, scheduling sunshine restart" >> "$LOG"
    # If the supervisor is running, let it bring Sunshine back (it watches the
    # child and keeps HEADLESS as-is). Otherwise restart Sunshine detached.
    SUP_PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/sunshine-supervise.pid"
    if [ -s "$SUP_PIDFILE" ] && kill -0 "$(cat "$SUP_PIDFILE" 2>/dev/null)" 2>/dev/null; then
        setsid nohup bash -c 'sleep 0.3; pkill -x sunshine' \
            >> "$LOG" 2>&1 < /dev/null &
    else
        setsid nohup bash -c 'sleep 0.5; pkill -x sunshine; sleep 1; exec sunshine' \
            >> "$LOG" 2>&1 < /dev/null &
    fi
    exit 0
fi

# --- 5. hand the desktop over to HEADLESS -----------------------------------
# handoff.sh enables HEADLESS, re-pins the managed workspaces to it (so a
# workspace switch cannot yank them back to the monitor), moves the physical
# workspaces over including the one that was focused, and focuses HEADLESS.
if [ -x "$HANDOFF" ]; then
    "$HANDOFF" to-headless >> "$LOG" 2>&1
else
    echo "$(date -Iseconds) ERROR: handoff.sh missing" >> "$LOG"
fi

echo "$(date -Iseconds) Client connected, workspaces handed off to $HEADLESS" >> "$LOG"

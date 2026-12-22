#!/bin/bash
# Runs when the Moonlight client disconnects (Sunshine global_prep_cmd "undo").
#
# Responsibilities (in order):
#   1. Resume hypridle (paused in sunshine-connect.sh).
#   2. Hand the desktop back to the physical monitor (handoff.sh to-physical):
#      this turns the lit monitor on, re-pins the managed workspaces to it,
#      moves the iPad/HEADLESS workspaces (including workspace 11) across, and
#      focuses the workspace that was active remotely. Nothing is left behind on
#      the HEADLESS output, so apps opened on the iPad remain visible on the
#      monitor after disconnecting.

LOG="$HOME/.local/share/sunshine-headless.log"
HANDOFF="$HOME/.local/bin/handoff.sh"

mkdir -p "$(dirname "$LOG")"

# --- 1. resume hypridle -----------------------------------------------------
pkill -CONT -x hypridle 2>/dev/null

# --- 2. hand the desktop back to the physical monitor -----------------------
if [ -x "$HANDOFF" ]; then
    "$HANDOFF" to-physical >> "$LOG" 2>&1
else
    echo "$(date -Iseconds) ERROR: handoff.sh missing" >> "$LOG"
fi

echo "$(date -Iseconds) Client disconnected, workspaces returned to physical monitor" >> "$LOG"

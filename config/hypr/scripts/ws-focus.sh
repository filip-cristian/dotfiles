#!/bin/bash
# Focus a workspace on whichever display is active, moving the workspace there
# first if it currently lives on the other one.
#
# Workspaces are handed between the physical monitor (DP-1) and the iPad's
# HEADLESS output by handoff.sh's watcher. Resolving the target through it means
# a number key (or a launcher/workspace click) can never focus a workspace that
# still sits on the HEADLESS output at 9999x0 or on the DPMS-dark laptop panel
# (eDP-1): the workspace is moved onto the lit, focused display first and the
# cursor follows it there. The laptop panel is never brought back by this path.

set -u

ws="${1:?usage: $0 <workspace|cycle>}"
HANDOFF="$HOME/.local/bin/handoff.sh"

if [ "$ws" = "cycle" ]; then
    dir="${2:-next}"
    if [ -x "$HANDOFF" ]; then
        exec "$HANDOFF" cycle "$dir"
    fi
    step="+1"
    [ "$dir" = "prev" ] && step="-1"
    hyprctl dispatch "hl.dsp.focus({workspace = \"e$step\"})" >/dev/null 2>&1 ||
        hyprctl dispatch "workspace e$step" >/dev/null 2>&1
    exit 0
fi

if [ -x "$HANDOFF" ]; then
    exec "$HANDOFF" focus "$ws"
fi

# Fallback if the helper has not been installed yet: dispatch directly on the
# focused output without lighting a dark monitor.
hyprctl dispatch "hl.dsp.focus({workspace = \"$ws\"})" >/dev/null 2>&1 ||
    hyprctl dispatch "workspace $ws" >/dev/null 2>&1

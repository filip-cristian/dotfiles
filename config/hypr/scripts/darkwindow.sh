#!/bin/bash
# Keep the frosted-glass plugin loaded across Hyprland upgrades, and give the
# session a way out of a bad shader without logging out.
#
# hyprpm stops loading the plugin as soon as Hyprland is upgraded under it
# ("headers are not up-to-date"), and repairing that needs root because hyprpm
# keeps its headers in /var/cache/hyprpm. The plugin is compatible with the
# running Hyprland regardless — the matching tag builds and loads cleanly — so
# the session keeps its own copy: build it against the installed headers, store
# it in ~/.local/lib/hypr, and load that directly. A rebuild only happens when
# the running commit changes, so a normal login just loads the existing .so.
#
#   darkwindow.sh ensure   build if stale, load, then reload once so
#                          modules/frosted.lua sees the plugin
#   darkwindow.sh off      unload and reload: windows go back to plain Hyprland
#                          with no restart (this is the escape hatch when a
#                          shader is wrong and every window shows an error badge)
#   darkwindow.sh status   what is built, what is loaded
#   darkwindow.sh toggle   what the keybind calls: off when it is on
#
# Both `ensure` and `off` are safe to run repeatedly.

set -u

LIB="${HDW_LIB:-$HOME/.local/lib/hypr}"
SO="$LIB/Hypr-DarkWindow.so"
MARK="$LIB/Hypr-DarkWindow.commit"
SRC="$HOME/.cache/hdw/Hypr-DarkWindow"
LOCK="${XDG_RUNTIME_DIR:-/tmp}/darkwindow-reloaded"

notify() {
    command -v notify-send >/dev/null 2>&1 && notify-send -a "darkwindow" "$1" "$2" >/dev/null 2>&1
    return 0
}

hypr_commit() {
    hyprctl version 2>/dev/null | sed -n 's/.*at commit \([0-9a-f]\{7,\}\).*/\1/p'
}

loaded() {
    hyprctl plugin list 2>/dev/null | grep -qi Hypr-DarkWindow
}

build() {
    local tag
    tag=$(hyprctl version 2>/dev/null | sed -n 's/^Hyprland \([0-9][0-9.]*\) .*/v\1/p')
    mkdir -p "$LIB" || return 1
    rm -rf "$SRC"
    # Release tag for the running version first; a -git build has no matching
    # tag, so fall back to the plugin's main branch.
    if ! { [ -n "$tag" ] && git clone -q --depth 1 --branch "$tag" \
            https://github.com/micha4w/Hypr-DarkWindow "$SRC" 2>/dev/null; }; then
        git clone -q --depth 1 https://github.com/micha4w/Hypr-DarkWindow "$SRC" 2>/dev/null || return 1
    fi
    make -C "$SRC" all -j"$(nproc)" >/dev/null 2>&1 || return 1
    [ -f "$SRC/out/hypr-darkwindow.so" ] || return 1
    install -m 755 "$SRC/out/hypr-darkwindow.so" "$SO" || return 1
    hypr_commit > "$MARK"
}

case "${1:-ensure}" in
ensure)
    if [ ! -f "$SO" ] || [ "$(cat "$MARK" 2>/dev/null)" != "$(hypr_commit)" ]; then
        build || { notify "Frosted glass unavailable" "Plugin build failed; windows stay opaque (see darkwindow.sh)"; exit 1; }
    fi

    if ! loaded; then
        hyprctl plugin load "$SO" >/dev/null 2>&1 || { notify "Frosted glass unavailable" "Plugin would not load; windows stay opaque"; exit 1; }
    fi

    # frosted.lua is evaluated before the plugin exists, so it bailed out at the
    # top. One reload applies it. The lock keeps a failing load from turning
    # that into a reload loop.
    if [ ! -e "$LOCK" ]; then
        : > "$LOCK"
        hyprctl reload >/dev/null 2>&1
    fi
    ;;
off)
    hyprctl plugin unload "$SO" >/dev/null 2>&1 || true
    rm -f "$LOCK"
    # Drop the window rule too, otherwise it names a shader that is no longer
    # registered and every window keeps its error badge.
    hyprctl reload >/dev/null 2>&1
    notify "Frosted glass off" "Windows are back to normal; darkwindow.sh ensure re-applies it"
    ;;
toggle)
    if loaded; then
        exec "$0" off
    else
        exec "$0" ensure
    fi
    ;;
status)
    echo "built:  $([ -f "$SO" ] && echo "$SO ($(cat "$MARK" 2>/dev/null))" || echo 'no')"
    echo "running commit: $(hypr_commit)"
    echo "loaded: $(loaded && echo yes || echo no)"
    ;;
*)
    echo "usage: $0 [ensure|off|status]" >&2
    exit 2
    ;;
esac

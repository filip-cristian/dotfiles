#!/bin/sh
# Build the HP LaserJet MFP queue over ipp-usb.
#
# The MFD is a plain USB device. With usblp blacklisted, ipp-usb claims the
# interface and advertises the printer as IPP Everywhere on localhost, so CUPS
# talks IPP to the device directly: no hplip, no vendor driver, and nothing to
# rebuild when a driver package breaks.
#
# The URI is discovered rather than typed in, because ipp-usb allocates its port
# at run time and the advertised host is whatever mDNS calls this machine. Both
# are rewritten to localhost, so the queue keeps working with mDNS off and does
# not pin a USB serial.
#
# install.sh runs this once; it is safe to re-run. `--status` reports the queue,
# `--test` also prints the CUPS test page.
set -eu

PRINTER="${PRINTER:-HP_M234d}"
IPPUSB_PORT="${IPPUSB_PORT:-60000}"     # http-min-port in /etc/ipp-usb/ipp-usb.conf

# lpadmin is trusted over the local socket for a wheel user on this machine, but
# fall back to sudo so the script also works under a stricter CUPS policy.
lpadmin_run() {
    lpadmin "$@" 2>/dev/null && return 0
    if [ "$(id -u)" -eq 0 ]; then
        lpadmin "$@"                    # re-run so the real error is visible
    else
        sudo lpadmin "$@"
    fi
}

status() {
    lpstat -v "$PRINTER" 2>&1 || true
    lpstat -p "$PRINTER" 2>&1 || true
    lpstat -o "$PRINTER" 2>&1 || true
    printf 'default: %s\n' "$(lpstat -d 2>/dev/null | sed 's/^system default destination: //')"
}

discover() {
    raw=$(ippfind -T 3 2>/dev/null | grep -m 1 'ipp://' || true)
    [ -n "$raw" ] || return 1
    port=$(printf '%s' "$raw" | sed -n 's#^ipp://[^/:]*:\([0-9][0-9]*\)/.*#\1#p')
    path=$(printf '%s' "$raw" | sed -n 's#^ipp://[^/]*\(/.*\)$#\1#p')
    [ -n "$port" ] || port="$IPPUSB_PORT"
    case "$path" in
        ""|"/") path="/ipp/print" ;;    # DNS-SD form carries no path
    esac
    printf 'ipp://localhost:%s%s\n' "$port" "$path"
}

if [ "${1:-}" = "--status" ]; then
    status
    exit 0
fi

if [ "${1:-}" != "--test" ] && [ -n "${1:-}" ]; then
    printf 'usage: %s [--status|--test]\n' "$0" >&2
    exit 2
fi

if ! uri=$(discover); then
    echo "cups-printer: no IPP printer discovered - is the MFD plugged in and ipp-usb running?" >&2
    exit 1
fi

# `-m everywhere` takes the PPD from the printer over IPP, which is what keeps
# this driverless.
lpadmin_run -p "$PRINTER" -E -v "$uri" -m everywhere
# A4 and single-sided are what this printer is used with here; duplex stays
# available per job as `lp -o sides=two-sided-long-edge`.
lpadmin_run -p "$PRINTER" -o media=A4 -o sides=one-sided
lpadmin_run -d "$PRINTER"

echo "cups-printer: $PRINTER -> $uri (default)"

if [ "${1:-}" = "--test" ]; then
    lp -d "$PRINTER" -t "CUPS test page" /usr/share/cups/data/testprint
fi

# pc-control skill for dotfiles

The `pc-control` skill provides self-driving automation for local desktop apps and browsers on Linux/Hyprland. It integrates two complementary drivers:

## What it does

- **CDP helper** (`scripts/cdp.mjs`) — for Chrome/Electron browsers (Blanc, Chromium, etc.) via DevTools debugging ports
- **cua-driver** (`scripts/cua-tool.mjs`) — for native Linux GUI apps via AT‑SPI (GTK, Qt, XWayland, etc.)

## Installation

The skill is now integrated into the main dotfiles installer (`install.sh`). During setup, you will be asked:

> "Would you like to install the pc-control skill for self-driving desktop apps?"

If you answer yes, it will:

1. Clone the skill from `https://github.com/earendil-works/pc-control.git` to `~/.agents/skills/pc-control`
2. Download and install `cua-driver` to `~/.local/bin/cua-driver`
3. Make scripts executable

## Usage

### Start the native driver (one‑time per session)

```bash
cd ~/.agents/skills/pc-control
./scripts/start-cua-driver.sh
```

This starts the cua‑driver daemon and verifies it's healthy.

### List available windows

```bash
node scripts/cua-tool.mjs get_accessibility_tree
```

This returns a JSON with running apps, their window IDs, titles, and coordinates.

### Launch an app

```bash
node scripts/cua-tool.mjs launch_app pavucontrol
```

### Click at window coordinates

```bash
~/.local/bin/cua-driver click --pid <pid> --x <x> --y <y>
```

Use `get_accessibility_tree` to find the PID and coordinates.

### Drive browsers (Blanc, Chromium, etc.)

```bash
# Start Blanc with debugging port
setsid env WAYLAND_DISPLAY=wayland-1 DISPLAY=:0 \
  /home/phil/.local/bin/blanc \
  --remote-debugging-port=9222 --remote-allow-origins=* \
  "https://example.com" &

# Use CDP helper
node scripts/cdp.mjs text
node scripts/cdp.mjs click 'Play Jazz in Spatial Audio'
```

### Verification

Always verify actions by re‑reading state:

- Media: check for `Pause <item>` buttons and advancing time
- Forms: read `document.body.innerText` after waiting
- Native: re‑run `get_accessibility_tree` or screenshot

## Documentation

Full usage and API docs are in `~/.agents/skills/pc-control/SKILL.md`.

## Troubleshooting

- If `cua-driver` fails to start, check `~/.local/bin/cua-driver` exists and is executable
- If `get_accessibility_tree` returns no windows, the daemon may not be running
- For Wayland, ensure `CUA_DRIVER_RS_ENABLE_WAYLAND=1` is set before starting the daemon
- The skill is safe: no side effects are applied without verification
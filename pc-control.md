# pc-control skill integration

The `pc-control` skill is now integrated into your dotfiles.

## What was added

- `scripts/install-pc-control.sh` — standalone script to install the skill
- `README-pc-control.md` — quick usage guide
- Modified `install.sh` — now prompts to install the skill during setup

## What it does

The skill provides two automation drivers for your Hyprland desktop:

1. **CDP helper** — for Chrome/Electron browsers (Blanc, Chromium) via DevTools debugging ports
2. **cua-driver** — for native Linux GUI apps via AT‑SPI (GTK, Qt, XWayland, etc.)

## Installation during dotfiles setup

When you run `./install.sh`, it will now ask:

> "Would you like to install the pc-control skill for self-driving desktop apps?"

If you answer yes, it will install the skill and `cua-driver` to `~/.local/bin/`.

## Manual install

If you skipped it during setup, run:

```bash
cd /home/phil/dotfiles
./scripts/install-pc-control.sh
```

## Quick start

```bash
# Start the native driver
cd ~/.agents/skills/pc-control
./scripts/start-cua-driver.sh

# List windows
node scripts/cua-tool.mjs get_accessibility_tree

# Launch an app
node scripts/cua-tool.mjs launch_app pavucontrol

# Drive browsers
node scripts/cdp.mjs text
node scripts/cdp.mjs click 'Play Jazz in Spatial Audio'
```

## Documentation

- Full docs: `~/.agents/skills/pc-control/SKILL.md`
- Quick start: `README-pc-control.md` in dotfiles root

## Troubleshooting

- If the daemon fails to start, check `~/.local/bin/cua-driver` exists
- For Wayland, set `CUA_DRIVER_RS_ENABLE_WAYLAND=1` before starting the daemon
- Always verify actions by re‑reading state
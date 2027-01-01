# dotfiles - My Dotfiles

This repository contains my personal system configuration files extracted directly from my machine. The configurations are managed using symlinks, meaning any changes made to configuration files on the system are instantly tracked here and ready to be committed.

## Configurations Included
* **Window Manager**: [Hyprland](config/hypr/) (configured via lua modules)
* **Shell**: [Fish](config/fish/) with [Starship Prompt](config/starship.toml)
* **Terminal Emulator**: [Kitty](config/kitty/)
* **Status Bar**: [Waybar](config/waybar/)
* **Notification Daemon**: [SwayNC](config/swaync/) (Sway Notification Center)
* **Application Launcher**: [Tofi](config/tofi/) (Rofi kept for the notification logout menu)
* **Music Visualizer**: [Cava](config/cava/)
* **Text Editor/IDE**: [VSCodium](config/VSCodium/) (user settings)
* **Personal AI agent**: [CowAgent](https://github.com/zhayujie/CowAgent) on Gemini Helium (free tier), with [hypruse](https://github.com/IlyasKhallouki/hypruse) as an MCP server for Hyprland computer use, reachable from the web and phone over Tailscale; see [CowAgent](#cowagent)
* **Model router**: [quota-router](scripts/quota-router), a local OpenAI-compatible router that sends local pi requests to z.ai, axforge, Kilo, LLM7, BlockRun and Cloudflare; see [Quota Router](#quota-router)
* **Desktop agent**: [Opensky](config/opensky/env.example) (voice and text control of the desktop, via the AUR `opensky-bin`)
* **Themes**: GTK 3.0 and GTK 4.0 configurations
* **System**: tailnet-only SSH, autologin, lid-always-on, shutdown-as-restart policy, Bluetooth audio target (see [`system/`](system/))

---

## Directory Structure

```text
dotfiles/
├── config/                  # Symlinked into ~/.config/
│   ├── cava/
│   ├── fish/
│   ├── gtk-3.0/
│   ├── gtk-4.0/
│   ├── hypr/
│   ├── kitty/
│   ├── opensky/
│   │   └── env.example         # key names only; the real keys stay in ~/.config/opensky/env
│   ├── axforge/
│   │   └── env.example         # axforge key name only
│   ├── cloudflare/
│   │   └── env.example         # Cloudflare token and account names only
│   ├── pi/
│   │   ├── models.json         # pi providers; `auto` points at the router
│   │   └── settings.json       # default provider/model: auto
│   ├── quota-router/
│   │   └── env.example         # which env file holds which key
│   ├── systemd/user/
│   │   └── quota-router.service
│   ├── rofi/
│   ├── tofi/
│   ├── starship.toml
│   ├── swaync/
│   ├── waybar/
│   └── VSCodium/
│       └── User/
│           └── settings.json
├── wallpapers/              # Wallpapers symlinked to ~/Pictures/Wallpapers
├── system/                  # Copied to /etc and /usr/local/bin (root-owned)
│   ├── etc/NetworkManager/conf.d/10-wifi-powersave-off.conf
│   ├── etc/ssh/sshd_config.d/20-tailscale.conf
│   ├── etc/plasmalogin.conf.d/autologin.conf
│   ├── etc/locale.conf
│   ├── etc/vconsole.conf
│   ├── etc/modprobe.d/usblp-blacklist.conf
│   ├── etc/systemd/logind.conf.d/10-lid-always-on.conf
│   ├── etc/systemd/system/sshd.service.d/10-tailscale.conf
│   ├── etc/systemd/system/systemd-poweroff.service.d/override.conf
│   ├── etc/systemd/system/systemd-halt.service.d/override.conf
│   ├── etc/systemd/system/bluetooth-audio-ready.service
│   ├── etc/systemd/system/amdgpu-streaming-perms.service
│   ├── usr/local/bin/sshd-tailscale-listen.sh
│   ├── usr/local/bin/bluetooth-audio-ready.sh
│   └── usr/local/bin/cups-printer.sh
├── scripts/                 # Helper scripts copied to ~/.local/bin
│   ├── opensky              # starts the patched Opensky copy
│   ├── opensky-prepare      # rebuilds that copy when the package updates
│   ├── opensky-asar.js      # reads app.asar without extra packages
│   └── quota-router         # local model router on 127.0.0.1:8790
├── install.sh               # Install and symlink script
├── packages.txt             # Native Arch packages installed on this system
├── packages.aur.txt         # AUR packages installed on this system
└── README.md                # This documentation
```

---

## Installation

To apply these configuration files onto a new system or restore them on your current system:

1. Clone or navigate to the repository directory:
   ```bash
   cd ~/dotfiles
   ```

2. Run the installer script:
   ```bash
   ./install.sh
   ```

### What the Install Script Does:
1. **Verifies Dependencies**: On Arch Linux, it checks if any native or AUR packages from `packages.txt` and `packages.aur.txt` are missing, and offers to install them automatically using `pacman` and your AUR helper (`yay`/`paru`).
2. **Safe Backups**: If you have existing files/directories at the target locations (e.g. `~/.config/kitty`), the script will automatically move them to a timestamped backup folder (`~/.config-backup-YYYYMMDDHHMMSS`) before linking. Your data will never be silently overwritten.
3. **Symlinks Configs**: Creates symbolic links from the repository's `config/` directory into `~/.config/`.
4. **Links Wallpapers**: Creates a symbolic link for `wallpapers/` into `~/Pictures/Wallpapers`, and installs `wallpaper-rotate.sh` (with the other helper scripts) so the set cycles hourly.
5. **Sets Default Shell**: Detects if your active shell is not Fish, and offers to automatically change it using `chsh`.
6. **Installs System Config**: Copies `system/` into `/etc` and `/usr/local/bin`, reloads systemd, and restarts `sshd` after validating its config with `sshd -t`. It then dry-runs the real power-off helper to confirm the shutdown-as-restart policy can still be overridden.
7. **Enables Services**: `sshd`, `tailscaled` (plus Tailscale SSH via `tailscale set --ssh`), `plasmalogin` for autologin, `bluetooth` with the `bluetooth-audio-ready` unit, `battery-charge-limit` (pass-through charging, applied and reported at the end of the run), `cups`, and `asusd`. The USB printer queue is built at the end of the same run.
8. **Builds the Hyprland plugin**: runs `hyprpm add`/`enable`/`reload` for `Hypr-DarkWindow` at the tag matching the running Hyprland release, which is what draws the frosted-glass windows. Skipped (with the command to run) outside a Hyprland session.
9. **Prepares Opensky**: when `opensky-bin` is installed, builds the private patched copy of the app in `~/.local/share/opensky/app` (see [Opensky](#opensky-scriptsopensky)), creates `~/.config/opensky/env` with mode 600 if it is missing, writes the `.desktop` entry and links `opensky` into `/usr/local/bin`.
10. **Installs CowAgent and hypruse**: clones CowAgent to `~/CowAgent`, creates a Python 3.12 venv with `uv`, installs the requirements, installs `hypruse` and its agent skill, writes `~/cow/mcp.json` (hypruse MCP server) and `~/cow/AGENT.md`, creates `~/.cow/config.json` with the Gemini Helium key from `~/.config/opensky/env` and a random web password (mode 600), links `cowagent.service` and starts it. The console listens on the Tailscale IP, port 9899.
11. **Sets up the router**: links `config/pi/models.json` and `settings.json` into `~/.pi/agent`, creates `~/.config/axforge/env` and `~/.config/cloudflare/env` with mode 600 if they are missing, links the `quota-router.service` user unit, and enables and starts it. `scripts/quota-router` goes to `~/.local/bin` with the other scripts.

---

## System Configuration (`system/`)

These files are **copied**, not symlinked — `sshd` and `systemd` read them as root and may start before `/home` is mounted. Paths under `system/` mirror the real filesystem, so `system/etc/ssh/...` lands at `/etc/ssh/...`.

**Tailnet-only SSH.** Tailscale's own SSH server (`tailscale set --ssh`) owns TCP/22 on the Tailscale IP, so OpenSSH listens on **TCP/2222** and is bound to that IP only — never the LAN or the public internet. `20-tailscale.conf` sets the port and hardens auth (public keys only, no root, `AllowUsers phil`). The `ListenAddress` is not hardcoded: the `sshd.service` drop-in runs `sshd-tailscale-listen.sh` as `ExecStartPre`, which writes `/etc/ssh/sshd_config.d/21-tailscale-listen.conf` from the current `tailscale ip -4` at every start. That generated file is deliberately untracked — it holds a node-specific address. Connect from another tailnet device with `ssh phil@larp-1` (Tailscale SSH, tailnet identity, no key) or `ssh -p 2222 phil@<tailscale-ip>` for OpenSSH (an entry in `~/.ssh/authorized_keys` is required, and none is installed by default). Note that `tailscale up` without `--ssh` can clear the Tailscale SSH preference; re-run `tailscale set --ssh` if port 22 refuses connections from peers.

**Autologin.** `plasmalogin` logs `phil` straight into the `hyprland.desktop` session and relogs in if it exits, so the machine comes back to a usable desktop after a restart or a crash with nobody at the keyboard.

**Lid close never suspends.** `logind.conf.d/10-lid-always-on.conf` sets all three lid switches and `IdleAction` to `ignore`. The lid is how this laptop is parked while it keeps streaming; a suspend would take the Sunshine session and the tailnet with it. All three lid keys matter because logind checks docked first, then AC, then battery.

**Pass-through charging.** `battery-charge-limit.sh` (a systemd unit plus a udev rule) keeps the cells idle while the adapter is plugged in: the charge limit is set to the current capacity when that is above the 80% floor, or to the floor when it is below it, so the EC stops charging right there and the laptop runs off AC. Unplugging restores 100%, so it leaves the house full. Pinning the limit to the capacity — rather than a fixed 80 — is what records "stop here" at the top end: with the battery already at 100%, a limit of 80 has nothing left to stop. `battery-charge-limit.sh --status` prints capacity, status, limit and AC state, and `CHARGE_FLOOR` overrides the floor. The waybar battery readout is `custom/battery` running `scripts/battery-display.sh`, which shows `passthrough (100%)` while the limit is holding instead of the stock module's misleading `Full`, and keeps the icon/percentage readout otherwise. The old `asusctl -c 80` call in `autostart.lua` is gone: two owners of the same sysfs value fight each other at every login.

**Machine basics.** `locale.conf` pins `LANG=en_US.UTF-8`; `vconsole.conf` sets the console keymap to `mod-dh-iso-us` so the TTY matches the Colemak-DH layout used in the session; `modprobe.d/usblp-blacklist.conf` blacklists `usblp` so `ipp-usb` can drive a USB printer directly.

**Printing.** The HP LaserJet MFP M234d is a USB-only device and is deliberately driverless: `usblp` is blacklisted so `ipp-usb` claims the interface and advertises the MFD as IPP Everywhere on `localhost`, and CUPS speaks IPP to that. `cups-printer.sh` builds the queue from what discovery reports — rewriting the advertised host and port to `localhost`, since ipp-usb allocates its port at run time and the advertised name is this machine's mDNS name — then makes `HP_M234d` the default, A4, single-sided. `-m everywhere` pulls the PPD from the printer itself, so there is no driver package to keep in sync with a CUPS or kernel update. The installer runs it once; `--status` reports the queue and its jobs, `--test` prints the CUPS test page. `ipp-usb` is udev-activated, so there is no unit to enable, while `cups` is enabled. Duplex is per job: `lp -o sides=two-sided-long-edge`.

**Shutdown becomes restart.** `systemctl poweroff` and `systemctl halt` still run the normal shutdown sequence, but the units' `SuccessAction=reboot-force` makes the machine come back up instead of powering down. With autologin configured, the session returns on its own.

**Powering off for real.** `SUPER + SHIFT + Q` runs `poweroff-now.sh`: it writes a runtime drop-in (`/run/systemd/system/systemd-poweroff.service.d/zz-real-poweroff.conf`, `SuccessAction=poweroff-force`), reloads systemd, checks the override actually won, and only then powers off. `/run` is a tmpfs, so the override is gone at the next boot and the machine is back to reboot-instead-of-poweroff — this script stays the only way to cut power. It needs root or passwordless `sudo` (`sudo -n`), because it is triggered by a keybind with no terminal to prompt on. `poweroff-now.sh --dry-run` proves the override works without powering anything off.

**Docked laptop panel.** While an external monitor is attached the laptop panel goes dark, so workspaces and new windows are on the screen you are actually looking at. `SUPER + ALT + E` (`config/hypr/scripts/panel.sh toggle`) brings the panel back and puts it away again; the choice is remembered in `$XDG_RUNTIME_DIR/panel-forced-on` so a config reload cannot undo it.

The switch is **DPMS**, not disabling the output. A disabled output takes its workspaces and the cursor with it, which is exactly how you end up staring at a wallpaper with no pointer while applications launch somewhere invisible. Every path through `panel.sh` ends by focusing a lit output, and focusing an output warps the cursor into it. The panel is also parked beside the monitor (`eDP-1` at `3440x0`) *before* it is darkened, so bringing it back never drops it on top of the live screen, and it is put back at the origin when no monitor is attached. Monitor positions are explicit everywhere, never `auto`: auto places an output beyond the right-most monitor, and the HEADLESS streaming display sits at `9999x0`. The panel's position is computed at load from the external output's geometry (its right edge), so the two never overlap — Hyprland warns about overlapping layouts, and the pointer would land on the wrong screen at the seam.

**Workspace handoff between the monitor and the iPad.** `scripts/handoff.sh` keeps the desktop on whichever display is active: the physical monitor (`DP-1`) or the `HEADLESS` output Sunshine streams to the iPad. A background watcher (`handoff.sh watch`, started from `autostart.lua`) follows monitor focus, re-pins workspaces 1-11 to the active output and moves the workspaces (including their windows, and the workspace that was focused) across. So focusing the iPad's HEADLESS display hands the monitor's apps to the iPad, and focusing the monitor hands the iPad's workspaces back to it. `SUPER + N` and scrolling the waybar workspace strip go through the same helper (`ws-focus.sh`), so switching to a workspace that lives on the other output moves it onto the active display instead of stranding the cursor or the launcher on an offscreen / DPMS-dark screen, and the scroll cycle includes populated non-persistent workspaces as well as the persistent desktop ones. The laptop panel (`eDP-1`) is never a handoff target while an external monitor is attached. Sunshine's connect/disconnect hooks call `handoff.sh to-headless` / `to-physical` directly, so connecting moves the desktop to the iPad and disconnecting moves the iPad workspaces onto the monitor without blanking the monitor during the stream. Sunshine runs under `scripts/sunshine-supervise.sh`, which restarts it if it crashes (e.g. the PulseAudio abort on disconnect) and finishes the cleanup the interrupted session skipped: resumes `hypridle` and hands the desktop back to the monitor. Because Sunshine's `global_prep_cmd` only runs when an app is launched or quit (not when Moonlight pauses and resumes the same session), `scripts/sunshine-session-watch.sh` tails Sunshine's log and runs the connect/disconnect hooks on every `CLIENT CONNECTED` / `CLIENT DISCONNECTED` event. Both the watcher and the supervisor outlive a Hyprland restart (`pkill hyprland`), so they re-resolve the live compositor from its lock file instead of keeping the dead session's socket, and the supervisor restarts Sunshine with a fresh HEADLESS output when the session changes. A `config.reloaded` hook runs `handoff.sh reload`, which restores the recorded display/workspace and guards the watcher for a few seconds, so Hyprland's auto-reload (e.g. editing a file in this repo) cannot reset focus to the physical monitor and strand an active tablet stream.

**Streaming performance.** The host encodes HEVC through VA-API at the iPad's native 2732x2048@60 at true scale 1.5 (~1821x1365 logical; `misc.lua` sets `debug:disable_scale_checks = true` so Hyprland keeps 1.5 instead of snapping to 4/3, while staying native avoids Moonlight resampling the frame) with `vaapi_quality = quality`; the default `auto` sent quality level 0, the fastest/coarsest preset (BLBRC is not supported by this AMD driver). While a client is connected `sunshine-connect.sh` switches power-profiles-daemon to `balanced` (saving the previous profile, normally `power-saver` from `autostart.lua`) and pins the iGPU to the `high` DPM state; `sunshine-disconnect.sh` / the supervisor restore both. `performance` was measured to pin the CPU near 4.5 GHz even at ~4% load and drive the fan to ~5200 RPM, while giving the same GPU encoder clock as `balanced`; `balanced` plus `high` DPM keeps encoding latency low at ~68 °C / ~3300 RPM. The GPU sysfs attribute is made group-writable by the systemd unit `amdgpu-streaming-perms.service` (`chgrp wheel`, mode 0664); without it the hook skips the GPU write. `/usr/bin/sunshine` needs `setcap 'cap_sys_admin,cap_sys_nice=ep'` and `phil - nice 40` in `/etc/security/limits.conf` (or an equivalent `RLIMIT_NICE`) so its EGL/encoder threads can take the intended negative nice priorities; the Arch package ships only `=p`, and without the higher nice limit later session threads log `setpriority failed for nice -10/-15`. NetworkManager Wi-Fi power-save is explicitly disabled through the tracked `/etc/NetworkManager/conf.d/10-wifi-powersave-off.conf` drop-in (`wifi.powersave = 2`), and `install.sh` also applies that value and `iw ... set power_save off` to existing Wi-Fi profiles/interfaces without bouncing the link. Bitrate, frame rate and codec are chosen by Moonlight — the host only caps via `max_bitrate` (0 = follow the client) — so set the Moonlight bitrate explicitly: this 5 GHz link (160 MHz HE, ~1 Gbit/s PHY, sub-millisecond RTT, no loss) comfortably supports 30-60 Mbps at 60 fps HEVC, while 2 Mbps leaves text and motion soft no matter how the host is tuned. `fec_percentage = 10` leaves 10% for loss recovery, enough for this lossless local link while cutting FEC airtime overhead in half.

**Idle blanks only the laptop panel.** `hypridle.conf` names `eDP-1` in its DPMS listener, so the 90-second idle timeout can darken the laptop panel and nothing else — the external monitor stays lit however long the machine sits untouched. On resume the listener runs `panel.sh sync` instead of blindly re-enabling the panel, so touching the keyboard while docked does not bring the laptop screen back to life.

**Monitor refresh.** `DP-1` is pinned to `3440x1440@180.00Hz`. Left to itself the display advertises `3440x1440@60` as its EDID-preferred mode, which is the one mode nobody wants.

**Bluetooth: a speaker, and this laptop as one.** `blueman` is the GUI — `SUPER + ALT + B` opens the device manager, and the applet sits in the waybar tray. The `bluetooth` service is enabled by the installer and `bluez-utils` is in `packages.txt`; without `bluez-utils` there is no `bluetoothctl` for the scripts to drive. The adapter advertises the A2DP **Sink** role out of the box, so a phone can pair and stream here. Two pieces make that actually work:
- `bluetooth-audio-ready.service` — BlueZ restores neither pairability nor discoverability across a reboot, so this oneshot puts the adapter back into "pairable, discoverable, no timeout" at every boot. Without it the machine is invisible to phones until you poke it.
- `scripts/bt-audio-bridge.sh` (started from `autostart.lua`) — PipeWire presents an incoming A2DP stream as an audio *source* (`bluez_input.<MAC>`), and a source is never auto-linked to an output, so the phone reports "connected" and plays into silence. The bridge loopbacks each such source to the current default sink, rebuilds the loopback if the default sink changes mid-stream (the speaker connecting, say), and drops it when the phone disconnects.

That gives the chain you want: phone —A2DP—> laptop —loopback—> whatever the default sink is, i.e. the Bluetooth speaker.

**Casting from Android.** Make the adapter findable — `bluetooth-audio-ready.service` does it at every boot (`discoverable on`, `DiscoverableTimeout=0`, so it never times out), or poke it once with `bluetoothctl discoverable on`. On the phone: Settings → Connected devices → Pair new device → **larp**, accept the code on both sides, allow media audio, then just play something. Android sends it over A2DP and it leaves through the laptop's default sink. No app and no screen mirroring: the phone appears as an audio source, not a remote display.

Audio follows the *default* sink, so if you want it out of the speaker rather than the laptop's own speakers, make the speaker the default: `pactl list short sinks` for the `bluez_output.<MAC>.1` name, then `pactl set-default-sink bluez_output.<MAC>.1`. `bt-audio-bridge.sh` follows a default-sink change mid-stream and rebuilds its loopback.

**Bluetooth audio stability.** `system/etc/modprobe.d/btusb-autosuspend.conf` and `system/etc/udev/rules.d/50-bluetooth-no-autosuspend.rules` keep the combo radio (`0489:e0f5` — Wi-Fi and Bluetooth share it) out of USB runtime autosuspend. `btusb` enables autosuspend with a 2 second delay, and a controller streaming A2DP is never idle, so the USB stack suspends and resumes it continuously: the HCI queue stalls and the whole machine hitches every couple of seconds, while the kernel log fills with `Unexpected start frame (len 676)` and `ACL packet for unknown connection handle` as the 676-byte aptX HD frames are dropped. With autosuspend pinned off, those frames get through. If a particular link is still marginal, the phone-side codec is the remaining lever — aptX or SBC-XQ are far less demanding than aptX HD.

**Pairing without a passkey.** `scripts/bt-agent.sh` keeps a `NoInputNoOutput` agent in the default slot, so BlueZ uses Just Works pairing: no code appears on either side and the phone only asks you to confirm the device. Without an agent on the session bus, a phone-initiated pairing deadlocks — the phone shows a passkey prompt and nothing on this machine ever answers it, so the pairing cannot be completed from both sides.

**Speaker keep-alive.** Speakers power themselves off after 10-20 minutes of silence, which turns every listen into a re-pair. `scripts/bt-keepalive.sh` (started from `autostart.lua`) streams a 25 Hz sine at about -66 dBFS into any connected `bluez_output.*` sink. That is far below what the speaker can reproduce and below the room's noise floor, so nothing is audible — but it is a non-silent digital stream, which is what auto-standby watches for. Digital silence would not work: all-zero samples look like "no audio" to most firmware. It never targets the laptop's own speakers, and it idles while nothing Bluetooth is attached.

**Frosted glass windows.** Every window is translucent and the blur behind it reads as frosted glass. The transparency is a shader rather than an opacity value: [Hypr-DarkWindow](https://github.com/micha4w/Hypr-DarkWindow) (built with `hyprpm`) runs `config/hypr/shaders/frosted.glsl` over each window's fragment shader, lowering its alpha and adding a faint milky glaze, so text keeps its weight while the desktop shows through. `config/hypr/modules/frosted.lua` registers that shader (`frostOpacity`, `frostTint`, `frostGrain` are the knobs) and applies it to every window except fullscreen ones, where a game or stream should stay opaque. The old per-app `opacity` rules for kitty, VSCodium and LibreWolf are gone — they would stack on top of the shader. hyprpm builds against the running Hyprland's ABI, so the plugin has to be rebuilt after a Hyprland upgrade (`hyprpm update`); until then `frosted.lua` finds no plugin and windows are simply opaque.

**Wallpapers rotate hourly.** `hyprpaper` reads its wallpaper once at startup and only ever changes it over IPC, so no config can re-time one on its own: `scripts/wallpaper-rotate.sh` (started from `autostart.lua`) walks the five wallpapers listed in it — the static one `hyprpaper.conf` starts with, then the four abstract 5K ones — and moves to the next every hour. Index 0 is that startup wallpaper, so the first change lands an hour after login rather than at login. Each output is named in the IPC call instead of using hyprpaper's "all outputs" form, which skips an output that is currently dark and would leave the DPMS-off laptop panel showing the old image. The position is remembered in `$XDG_RUNTIME_DIR/wallpaper-rotate.idx`, and a restarted watcher adopts whatever hyprpaper is already showing instead of snapping back. `WALLPAPER_INTERVAL` overrides the hour (`WALLPAPER_INTERVAL=10 wallpaper-rotate.sh` to test). The four 5120px sources are kept at 3840px in `wallpapers/`: the panel and the monitor top out at 3440 pixels wide, so the extra rows only cost memory to decode.

**Status bar.** Waybar draws nothing of its own — `window#waybar` is fully transparent, so the bar is just its modules floating over the wallpaper with no glass strip behind them — and it is 900px wide, centred. Everything is Google Sans (`ttf-google-sans-hinted`, AUR) at weight 400, the clock at 500 in white, and the volume and battery at 400 in white so the white does not pull the eye off the time. The whole bar sits at 60% opacity, and `GeistMono Nerd Font` sits behind the text for the icon glyphs Google Sans has no codepoints for. Google Sans ships only Regular/Medium/Bold, so anything in between is rounded by fontconfig.

Revert any of it:
```bash
sudo rm -r /etc/systemd/system/systemd-poweroff.service.d \
           /etc/systemd/system/systemd-halt.service.d   # shutdown works again
sudo rm /etc/systemd/logind.conf.d/10-lid-always-on.conf    # lid close suspends again
sudo rm /etc/plasmalogin.conf.d/autologin.conf              # back to a login prompt
sudo rm /etc/modprobe.d/usblp-blacklist.conf                # usblp driver claims USB printers again
lpadmin -x HP_M234d                                         # printer queue removed
sudo rm /etc/locale.conf /etc/vconsole.conf                 # localed settings gone
sudo rm /etc/ssh/sshd_config.d/20-tailscale.conf \
        /etc/ssh/sshd_config.d/21-tailscale-listen.conf \
        /usr/local/bin/sshd-tailscale-listen.sh
sudo rm -r /etc/systemd/system/sshd.service.d
sudo systemctl daemon-reload && sudo systemctl restart sshd
sudo systemctl disable --now bluetooth-audio-ready.service   # adapter not discoverable at boot
sudo rm /etc/systemd/system/bluetooth-audio-ready.service \
        /usr/local/bin/bluetooth-audio-ready.sh
sudo systemctl disable --now bluetooth                       # no Bluetooth at all
sudo systemctl disable --now battery-charge-limit.service     # charges to 100 again
sudo rm /etc/systemd/system/battery-charge-limit.service \
        /etc/udev/rules.d/60-battery-charge-limit.rules \
        /usr/local/bin/battery-charge-limit.sh
hyprpm disable Hypr-DarkWindow                               # windows opaque again
hyprpm remove https://github.com/micha4w/Hypr-DarkWindow
```

---

## Opensky (`scripts/opensky`)

Opensky is the voice and text desktop agent from the AUR package `opensky-bin` (GPL/MIT app, `wlrctl` from the AUR and `wtype` from extra are its Hyprland helpers). Three problems on this machine make the packaged launcher unusable, so the repository ships its own:

1. **Wrong entry point.** `/usr/bin/opensky` passes the archive positionally; Electron 45 drops it and shows its own welcome window instead of the app. `scripts/opensky` passes `--app` explicitly.
2. **One display only.** Opensky 0.9.19 refuses to take a screen picture unless Hyprland reports exactly one output. This laptop has three (ultrawide, built-in panel, headless stream for Sunshine). `scripts/opensky-prepare` patches `hyprMonitor` in `app/linux.js` so the app works on the display that has the pointer, in that display's layout and scale.
3. **No key store found.** Electron picks its `basic_text` store here and refuses to save an API key. The launcher passes `--password-store=kwallet6`, which is the store this desktop actually runs (`ksecretd`).
4. **No wait on a rate limit.** A free key answers about 10–15 requests a minute, and Opensky uses one request per action step. A 429 error stopped the task at once. `scripts/opensky-prepare` adds `app/rate-limit.js` and makes `send()` in `app/chat-completions.js` use it: on a 429 or a 5xx answer it waits 2, 4, 8, 16 and 32 seconds (a little up or down) and asks again, up to five more times, and it uses `Retry-After` when the server sends one.
5. **Navy blue theme.** The app ships dark blue window surfaces. `scripts/opensky-prepare` adds `app/opensky-black.css`, loaded after `tokens.css` in each page, which makes the surfaces near-black and keeps the blue accents.

**Updates.** Nothing under `/usr/lib/opensky` is modified, so a package update is a normal `pacman -Syu`. `scripts/opensky` calls `opensky-prepare` on every start; that script hashes the installed `app.asar` and only rebuilds the private copy when the file changed. If a future version renames the patched function, the patch is skipped, the app still starts, and the script prints a warning instead of failing.

**Keys.** `~/.config/opensky/env` holds them (mode 600) and is never in git; it is created from `config/opensky/env.example`, which only lists the variable names:

```sh
# ~/.config/opensky/env
export GEMINI_API_KEY="AQ...."
```

A Google key on the free tier allows about 10–15 requests a minute, 250,000 input tokens a minute and 500 requests a day on `gemini-3.5-flash-lite` (other Flash models get 5 a minute and 20 a day), so the app is set to `gemini-3.5-flash-lite`. Limits count per project, and the day counts from midnight Pacific time. A run that uses a request every few seconds hits the per-minute limit; the retry patch above makes the app wait instead of stopping.

**Size.** The bar, setup and settings windows are scaled by `--force-device-scale-factor` (default 1.4). Override it per launch with `OPENSKY_SCALE=1.6 opensky`.

**Shortcuts.** `SUPER + B` opens the bar, `SUPER + ALT + ESC` stops a task; both live in `config/hypr/modules/opensky.lua`, together with the window rules that pin the bar and keep the annotation overlay out of focus. The file manager key (`SUPER + B`) was removed for this. The app's own shortcut in its settings is set to `Super+B` too.

## TailRemote

[TailRemote](https://tailremote.com) gives remote desktop access to this Hyprland session from the iPad/phone. The host service is `config/systemd/user/tailremote-host.service` (runs `tailremote up --direct` on port 7444). It waits for the Wayland socket, the Hyprland runtime dir and the Tailscale address, and it sets `WAYLAND_DISPLAY`, `HYPRLAND_INSTANCE_SIGNATURE` and `XDG_RUNTIME_DIR` itself — without those it starts with no displays and cannot capture the screen after a reboot.

The local source clone is `~/tailremote`. A small patch (`scripts/tailremote-no-token.patch`) lets peers in the Tailscale range (`100.64.0.0/10`) use the Direct listener without the 6-character code, and keeps the saved code stable across restarts. After rebuilding the package or pulling an update, reapply and rebuild:

```sh
cd ~/tailremote && patch -p1 < ~/dotfiles/scripts/tailremote-no-token.patch
cd linux/build && ninja && sudo cp tailremote /usr/bin/tailremote
systemctl --user restart tailremote-host.service
```

Open it at `http://100.72.138.90:7444/` from any tailnet device — no code or password needed. LAN devices still need the code from `tailremote direct token`.

## CowAgent

[CowAgent](https://github.com/zhayujie/CowAgent) (MIT) is the personal AI agent on this laptop. It replaced Kortix and Paseo. It runs on this machine: it plans tasks, runs tools and skills, keeps long-term memory, and serves a mobile-friendly web console plus phone apps. It uses the **free tier of Gemini Helium**; the Gemini API key already in `~/.config/opensky/env` is the one OpenSky uses.

**Install.** The project is cloned to `~/CowAgent` with a Python 3.12 venv at `~/CowAgent/.venv` (created with `uv`). `cow` is linked into `~/.local/bin/cow`. `config/systemd/user/cowagent.service` runs `app.py` at login and restarts it on failure. Agent state lives in `~/cow` (`AGENT.md`, `mcp.json`, `skills/`, memory); configuration lives in `~/.cow/config.json` (mode 600, holds the Gemini key and the web password). Neither is in this repo.

**Browser tool.** Playwright is installed in the venv. CowAgent uses the system Chromium (`/usr/bin/chromium`) through Playwright, so no separate Chromium download is needed. If the browser tool reports it is missing after a fresh install, run `cow install-browser` and restart the service.

**Web and phone.** The web console listens only on the Tailscale address:

```sh
http://100.72.138.90:9899     # or http://larp-1.tail16686c.ts.net:9899
```

There is no password: `web_password` in `~/.cow/config.json` is empty, so any device on the tailnet (iPad, phone) opens the console directly; nothing is exposed to the public internet. To bind elsewhere, change `web_host` and `web_port` in `~/.cow/config.json` and restart the service. The service waits for the Tailscale address (`100.72.138.90`) before it starts, so it keeps binding that address after a reboot. The Android/iOS apps can also pair with `cow pair` (run it from `~/CowAgent/.venv/bin/python -m cli.cli pair`).

**Model: Gemini Helium (free tier).** CowAgent's native Gemini provider is used:

```json
{
  "bot_type": "gemini",
  "model": "gemini-helium",
  "gemini_api_key": "<key from ~/.config/opensky/env>",
  "gemini_api_base": "https://generativelanguage.googleapis.com"
}
```

Use the native provider, not the custom OpenAI-compatible one. Google's OpenAI-compatible endpoint needs the Gemini `thought_signature` echoed back on tool calls; CowAgent's OpenAI path drops it, so the second turn fails with HTTP 400. The native provider keeps the raw Gemini parts (`_gemini_raw_parts`) and works. The free tier is rate limited, and Google says free-tier prompts may be used to improve its products. A 429 is a rate limit, not a key problem.

**Fallback chain (`chat_fallback`).** When the primary model fails for good (a 429 quota error switches at once), CowAgent walks this ordered chain and answers on the first model that works. The chain is in `~/.cow/config.json` and can also be edited in the web console under Models → Main Model Fallback:

1. `gemini/gemini-3-flash-preview`
2. `gemini/gemini-3.5-flash-lite`
3. `gemini/gemini-3.1-flash-lite`
4. `gemini/gemini-flash-lite-latest`
5. `gemini/gemini-4-hydrogen`
6. `custom:zai` → `glm-4.5-flash` (key from `~/.config/opensky/env`, `OPENSKY_CUSTOM_API_KEY`)
7. `custom:kilo` → `kilo-auto/free` (no key)
8. `custom:llm7` → `gemma4:31b` (placeholder key `unused`)
9. `custom:blockrun` → `nvidia/nemotron-3-super-120b` (no key)
10. `custom:axforge` → `deepseek-v4.1-flash` (key from `~/.config/axforge/env`)
11. `custom:cloudflare` → `@cf/zai-org/glm-4.7-flash` (account and token from `~/.config/cloudflare/env`)

The first five use the same Gemini key on other Google models; the rest are OpenAI-compatible custom providers with their keys in `~/.cow/config.json`. Free providers may answer 429, 402 or 503 at any time; the chain then moves to the next link, and a run stays on the link that answered. `gemini-4-hydrogen` works but is slow with large agent prompts, so it sits after the fast Google models. Check the active link in `journalctl --user -u cowagent.service -f` (`falling back to ...`).

**Computer use with hypruse.** [hypruse](https://github.com/IlyasKhallouki/hypruse) is the Hyprland computer-use server and CLI. It runs over Hyprland IPC with no root, no portals and no ydotool, and it works on its own workspaces (99 down to 90) so the pointer and focus stay with you. It is installed user-local with `uv tool install hypruse` (`~/.local/bin/hypruse`), its skill is in `~/.agents/skills/hypruse`, and a copy is in `~/cow/skills/hypruse`.

CowAgent reads `~/cow/mcp.json` in the standard Claude/Cursor `mcpServers` format and supports stdio, SSE and streamable HTTP:

```json
{
  "mcpServers": {
    "hypruse": {
      "command": "/home/phil/.local/bin/hypruse",
      "args": ["serve"],
      "tool_name_prefix": "hypruse_",
      "timeout": 120
    }
  }
}
```

This gives the agent 14 tools (`hypruse_desktop`, `hypruse_screenshot`, `hypruse_click_ui`, `hypruse_keyboard`, `hypruse_launch`, ...). `~/cow/AGENT.md` tells it to use those tools for desktop control, load the hypruse skill first, and never use `cua-driver` or `wtype` directly. The service inherits the Hyprland session variables (`WAYLAND_DISPLAY`, `XDG_RUNTIME_DIR`, `HYPRLAND_INSTANCE_SIGNATURE`) from the systemd user manager.

`~/.cow/config.json` sets `agent_permission_mode` to `full-access` for an autonomous agent; change it to `workspace-write` or `read-only` for a tighter scope. No console password is set, and only tailnet devices can reach the port.

Check it:

```sh
systemctl --user status cowagent.service
journalctl --user -u cowagent.service -f
hypruse doctor
hypruse desktop
```

Update it:

```sh
git -C ~/CowAgent pull
"$HOME/.local/bin/uv" pip install --python ~/CowAgent/.venv/bin/python -r ~/CowAgent/requirements.txt
systemctl --user restart cowagent.service
```

**Removing it.**

```sh
systemctl --user disable --now cowagent.service
rm -f ~/.config/systemd/user/cowagent.service
rm -rf ~/CowAgent ~/.cow ~/cow
```

---

## Quota Router (`scripts/quota-router`)

`quota-router` is a small local web server on `http://127.0.0.1:8790/v1` that speaks the OpenAI chat API. Local pi uses it through the `auto` provider in `~/.pi/agent/models.json`. CowAgent does not use it: its native Gemini provider calls Gemini Helium directly. It also accepts one model per provider.

**Which upstream a request goes to:**

| Model | Order tried |
| --- | --- |
| `auto`, small prompt (≤ 8000 est. tokens) | z.ai `glm-4.5-flash` → Kilo `kilo-auto/free` → LLM7 `gemma4:31b` → BlockRun `nvidia/nemotron-3-super-120b` → axforge `deepseek-v4.1-flash` → Cloudflare `@cf/zai-org/glm-4.7-flash` |
| `auto`, big prompt | axforge `deepseek-v4.1-flash` → z.ai `glm-4.5-flash` → Kilo → LLM7 → BlockRun → Cloudflare |
| `cf` | Cloudflare only |
| `kilo`, `kilo/<model>` | Kilo only |
| `llm7`, `llm7/<model>` | LLM7 only |
| `blockrun`, `blockrun/<model>` | BlockRun only |
| `glm-…`, `zai-…` | z.ai only |
| anything else | axforge, then Cloudflare |

A provider that refuses a request (quota gone, 401–404, 429, 5xx, unreachable) is skipped for a while: 10 min for auth/quota errors, 60 s for 429, 30 s for 5xx, and 1 hour when Cloudflare says the daily 10,000 free neurons are used up. Later requests try the providers that are still up first. 5xx errors are retried twice before switching. Calls run one at a time, because a free axforge account allows only one call at once.

**Keys.** Never in git. Each file is mode 600:

| Provider | File | Variables |
| --- | --- | --- |
| z.ai (free) | `~/.config/opensky/env` | `OPENSKY_CUSTOM_API_KEY` (the key Opensky already uses) |
| axforge | `~/.config/axforge/env` | `AXFORGE_API_KEY` |
| Cloudflare Workers AI | `~/.config/cloudflare/env` | `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` |
| Kilo, LLM7, BlockRun | `~/.config/<name>/env` | `KILO_API_KEY`, `LLM7_API_KEY`, `BLOCKRUN_API_KEY` (all optional; the free tiers work without a key) |

The free tiers are not unlimited. Cloudflare gives 10,000 neurons a day and resets at 00:00 UTC. LLM7 has a per-minute free allowance that recovers in a minute or so. BlockRun's free pool often says "free model capacity exhausted" (429); when that happens the router skips it for a minute.

**Service.** `config/systemd/user/quota-router.service` is linked to `~/.config/systemd/user/`, enabled for `default.target`, and restarted on failure. The install script starts it. To check it:

```sh
systemctl --user status quota-router
curl -sS http://127.0.0.1:8790/v1/models
tail -5 ~/.local/state/quota-router.log     # one JSON line per request
```

Each log line shows `wanted` (the model asked for), `upstream`, `model`, `status`, and `fallback: true` with `down_for` seconds when a provider was skipped. Tunables such as `QUOTA_ROUTER_SMALL_TOKENS` and `QUOTA_ROUTER_CF_MODEL` are listed in `config/quota-router/env.example`.

---

## Managing Your Dotfiles

Because the configurations are symlinked, editing any file under `~/.config/` (for example, tweaking your `kitty.conf` or `hyprland.lua`) will immediately update the files in this repository.

To save and push changes:
```bash
cd ~/dotfiles
git status
git add .
git commit -m "Update configuration"
git push
```

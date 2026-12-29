-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
   hl.on("hyprland.start", function () 
   hl.exec_cmd("waybar")
   hl.exec_cmd("swaync")
   hl.exec_cmd("hyprpaper")
   -- Frosted glass: build the shader plugin if Hyprland has moved on since it
   -- was last built, load it, and reload once so modules/frosted.lua sees it.
   -- hyprpm itself refuses to load across a Hyprland upgrade, so this owns the
   -- plugin (see the script for why).
   hl.exec_cmd("~/.config/hypr/scripts/darkwindow.sh ensure")
   -- hyprpaper only ever changes wallpaper over IPC, so this watcher is what
   -- rotates the set hourly (see scripts/wallpaper-rotate.sh).
   hl.exec_cmd("~/.local/bin/wallpaper-rotate.sh")
   hl.exec_cmd("hypridle")
   -- Paseo daemon (AUR paseo-bin). The unit is static, so nothing pulls it in
   -- at login; start it once the session exists. It runs the `pi` CLI with the
   -- `auto` provider, so the quota-router applies unchanged.
   hl.exec_cmd("systemctl --user start paseo.service")
   hl.exec_cmd("systemctl start power-profiles-daemon.service")
   hl.exec_cmd("powerprofilesctl set power-saver")
   -- Charge limit is not set from here: battery-charge-limit.service owns it,
   -- because the right value depends on AC state, not on the session starting.
   hl.exec_cmd(os.getenv("HOME") .. "/.config/waybar/scripts/oled_protection.sh")
   -- supervise: restart sunshine if it crashes on disconnect, and recover
   -- hypridle/handoff state that the skipped undo hook never cleaned up.
   hl.exec_cmd("~/.local/bin/sunshine-supervise.sh")
   -- Sunshine's prep_cmd only fires when an app launches/quits; this watcher
   -- follows its log so a Moonlight pause/resume still hands the desktop back
   -- to the monitor and returns it to the tablet on reconnect.
   hl.exec_cmd("~/.local/bin/sunshine-session-watch.sh")
   -- Hand the desktop between the physical monitor and the iPad's HEADLESS
   -- output as focus moves between them (see scripts/handoff.sh).
   hl.exec_cmd("~/.local/bin/handoff.sh watch")
   -- Bluetooth: tray icon (pair/connect devices, incl. the speaker) and the
   -- bridge that plays audio a phone streams to this machine out of the
   -- current default sink.
   hl.exec_cmd("blueman-applet")
   -- Code-free pairing: keeps a NoInputNoOutput agent in the default slot, so a
   -- phone pairing does not stall waiting for a confirmation this side never
   -- shows. Runs after blueman-applet, which registers an agent of its own.
   hl.exec_cmd("~/.local/bin/bt-agent.sh")
   hl.exec_cmd("~/.local/bin/bt-audio-bridge.sh")
   -- Keeps a connected Bluetooth speaker from powering itself off during
   -- silence (inaudible 25 Hz tone, Bluetooth outputs only).
   hl.exec_cmd("~/.local/bin/bt-keepalive.sh")

 end)

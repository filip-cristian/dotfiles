---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal    = "kitty"
local fileManager = "dolphin"
local menu        = "tofi-drun"

---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- App shortcuts
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + S", hl.dsp.window.close())
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch exit"))
-- Shut down for real: the system policy turns a normal poweroff into a restart
-- (system/etc/systemd/system/systemd-poweroff.service.d), so this neutralises it
-- for one shutdown. Installed to ~/.local/bin by install.sh.
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exec_cmd("~/.local/bin/poweroff-now.sh"))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(fileManager))
-- Bluetooth manager: pair the speaker, or pair a phone that streams to this
-- machine. The same applet also lives in the waybar tray.
hl.bind(mainMod .. " + ALT + B", hl.dsp.exec_cmd("blueman-manager"))
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd(menu))
-- Default browser (also the xdg default for http/https, see mimeapps.list).
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd("blanc"))
-- Fullscreen toggle
hl.bind("ALT" .. " + space", hl.dsp.window.fullscreen())

-- Asusctl Charge Limit (Bypass Charging)
hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd("asusctl -c 80 && notify-send 'Asusctl' 'Bypass Charging Enabled (80%)'"))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.exec_cmd("asusctl -c 100 && notify-send 'Asusctl' 'Full Charging Enabled (100%)'"))

-- Screenshot: select region, save to ~/Downloads and copy to clipboard
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh"))
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))

-- Layout toggle (Scrolling <-> Dwindle)
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("~/.config/hypr/scripts/toggle_layout.sh"))

-- Turn screen back on (DPMS ON)
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.exec_cmd("~/.config/hypr/scripts/screen_on.sh"))
hl.bind(mainMod .. " + Escape",    hl.dsp.exec_cmd("~/.config/hypr/scripts/screen_on.sh"))

-- Laptop panel: bring it back when docked (and put it away again). The script
-- also parks the cursor on whichever output is lit, so the panel can never be
-- re-enabled into a state you cannot point at.
hl.bind(mainMod .. " + ALT + E", hl.dsp.exec_cmd("~/.config/hypr/scripts/panel.sh toggle"))

-- Frosted glass on/off. One modifier and one key on purpose: this is the way
-- out when a shader is wrong and every window is showing the plugin's error
-- badge, so it has to be reachable without a terminal or a logout.
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd("~/.config/hypr/scripts/darkwindow.sh toggle"))

-- Navigation (Colemak-DH NEIO) - Like Arrow Keys
-- N=Left, I=Up, O=Right. Down moved to SHIFT+E: SUPER + E opens Opensky
-- (modules/opensky.lua), and one key cannot do both.
hl.bind(mainMod .. " + N", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + O", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + I", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.focus({ direction = "down" }))

-- Move active window (Alt + NEIO) - same directions as focus keys
hl.bind("ALT + N", hl.dsp.window.move({ direction = "left" }))
hl.bind("ALT + O", hl.dsp.window.move({ direction = "right" }))
hl.bind("ALT + I", hl.dsp.window.move({ direction = "up" }))
hl.bind("ALT + E", hl.dsp.window.move({ direction = "down" }))

-- Media Controls (Super + Arrows)
hl.bind(mainMod .. " + up",    hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind(mainMod .. " + down",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind(mainMod .. " + right", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind(mainMod .. " + left",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

-- Workspaces
-- Focus goes through ws-focus.sh: workspaces 1-5 are persistent and live on the
-- laptop panel, which panel.sh keeps DPMS-dark while docked, so a bare
-- focus({ workspace = i }) parked the cursor on an unlit screen. The script
-- lights that output first. Moving a window does not warp the cursor, so it
-- still dispatches directly.
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,             hl.dsp.exec_cmd("~/.config/hypr/scripts/ws-focus.sh " .. i))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Mouse binds
hl.bind(mainMod .. " + mouse_down", hl.dsp.exec_cmd("hyprctl dispatch layoutmsg move +col"))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.exec_cmd("hyprctl dispatch layoutmsg move -col"))
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
hl.bind("mouse:272", hl.dsp.exec_cmd("~/.config/hypr/scripts/waybar_click.sh"), { non_consuming = true })

-- Hardware keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

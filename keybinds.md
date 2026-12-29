# Keybinds Reference

This document contains the keybindings for my dotfiles configuration.

## Hyprland Window Manager

### App Shortcuts
| Key | Action |
|-----|--------|
| `Super + T` | Open terminal (kitty) |
| `Super + S` | Close current window |
| `Super + M` | Exit Hyprland |
| `Super + Shift + Q` | Power off system |
| `Super + Alt + B` | Open Bluetooth manager (blueman-manager) |
| `Super + V` | Toggle window float |
| `Super + A` | Open application launcher (tofi-drun) |
| `Super + F` | Open browser (blanc) |
| `Alt + Space` | Toggle fullscreen |

### System Controls
| Key | Action |
|-----|--------|
| `Super + Shift + B` | Set battery charge limit to 80% (Asusctl) |
| `Super + Shift + F` | Set battery charge limit to 100% (Asusctl) |
| `Super + P` | Take screenshot (region selection) |
| `Super + Shift + P` | Toggle pseudo-tiled |
| `Super + J` | Toggle split layout |
| `Super + L` | Toggle layout (Scrolling <-> Dwindle) |
| `Super + Shift + D` | Turn screen back on (DPMS ON) |
| `Super + Escape` | Turn screen back on (DPMS ON) |
| `Super + Alt + E` | Toggle laptop panel |
| `Super + G` | Toggle frosted glass effect |

### Navigation (Colemak-DH NEIO)
| Key | Action |
|-----|--------|
| `Super + N` | Focus left |
| `Super + O` | Focus right |
| `Super + I` | Focus up |
| `Super + E` | Focus down |
| `Alt + N` | Move window left |
| `Alt + O` | Move window right |
| `Alt + I` | Move window up |
| `Alt + E` | Move window down |

### Media Controls
| Key | Action |
|-----|--------|
| `Super + Up` | Increase volume by 5% |
| `Super + Down` | Decrease volume by 5% |
| `Super + Right` | Increase brightness by 5% |
| `Super + Left` | Decrease brightness by 5% |

### Workspaces
| Key | Action |
|-----|--------|
| `Super + 1-0` | Switch to workspace 1-10 |
| `Super + Shift + 1-0` | Move window to workspace 1-10 |
| `Super + Shift + S` | Move window to special workspace |

### Mouse Controls
| Key | Action |
|-----|--------|
| `Super + Mouse Down` | Move window column left |
| `Super + Mouse Up` | Move window column right |
| `Super + Left Click` | Drag window |
| `Super + Right Click` | Resize window |
| `Left Click` | Waybar click script |

### Hardware Keys
| Key | Action |
|-----|--------|
| `XF86AudioRaiseVolume` | Increase volume |
| `XF86AudioLowerVolume` | Decrease volume |
| `XF86AudioMute` | Toggle audio mute |
| `XF86AudioMicMute` | Toggle microphone mute |
| `XF86MonBrightnessUp` | Increase brightness |
| `XF86MonBrightnessDown` | Decrease brightness |
| `XF86AudioNext` | Next track (playerctl) |
| `XF86AudioPause` | Play/Pause (playerctl) |
| `XF86AudioPlay` | Play/Pause (playerctl) |
| `XF86AudioPrev` | Previous track (playerctl) |

## Terminal (Kitty)

The terminal configuration focuses on visual settings rather than keybinds. Keybinds are mostly handled by the shell (Fish).

## Shell (Fish)

The Fish shell configuration includes:
- Custom color scheme
- Starship prompt integration
- PATH modifications for Pi

## Notes

- **Super Key**: Windows key (main modifier)
- **Colemak-DH Layout**: Navigation uses Colemak-DH variant with NEIO for arrow keys (N=Left, E=Down, I=Up, O=Right)
- **Scripts**: Many keybinds execute custom scripts located in `~/.config/hypr/scripts/`
- **Audio**: Uses `wpctl` for volume control
- **Brightness**: Uses `brightnessctl` for display brightness control
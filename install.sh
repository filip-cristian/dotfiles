#!/bin/bash

# Exit on error
set -e

# Visual logging helpers
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

info() {
    printf "${BLUE}[INFO]${NC} %s\n" "$*"
}

warn() {
    printf "${YELLOW}[WARN]${NC} %s\n" "$*"
}

error() {
    printf "${RED}[ERROR]${NC} %s\n" "$*"
}

success() {
    printf "${GREEN}[SUCCESS]${NC} %s\n" "$*"
}

prompt_yes_no() {
    local question="$1"
    local default="${2:-Y}"
    local prompt_str
    if [[ "$default" == "Y" ]]; then
        prompt_str="[Y/n]"
    else
        prompt_str="[y/N]"
    fi
    
    read -rp "$(printf "${YELLOW}%s${NC} %s " "$question" "$prompt_str")" response
    case "$response" in
        [yY][eE][sS]|[yY])
            return 0
            ;;
        [nN][oO]|[nN])
            return 1
            ;;
        "")
            [[ "$default" == "Y" ]] && return 0 || return 1
            ;;
        *)
            return 1
            ;;
    esac
}

# Determine script and repository locations
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_CONFIG_DIR="$SCRIPT_DIR/config"
TARGET_CONFIG_DIR="$HOME/.config"
BACKUP_DIR="$HOME/.config-backup-$(date +%Y%m%d%H%M%S)"
BACKUP_CREATED=false

# 1. Package Installation (Arch Linux specific)
if [ -f "/etc/arch-release" ]; then
    info "Arch Linux detected. Verifying packages..."
    
    # Check native packages
    if [ -f "$SCRIPT_DIR/packages.txt" ]; then
        missing_native=()
        while IFS= read -r pkg || [[ -n "$pkg" ]]; do
            # Remove comments and whitespace
            pkg=$(echo "$pkg" | sed -e 's/#.*//' -e 's/[[:space:]]//g')
            [[ -z "$pkg" ]] && continue
            # -T (deptest) also accepts an installed package that *provides* this
            # name, so a waybar-cava-git install satisfies a "waybar" entry.
            if ! pacman -T "$pkg" &>/dev/null; then
                missing_native+=("$pkg")
            fi
        done < "$SCRIPT_DIR/packages.txt"
        
        if [ ${#missing_native[@]} -gt 0 ]; then
            warn "Missing native packages: ${missing_native[*]}"
            if prompt_yes_no "Would you like to install missing native packages?"; then
                sudo pacman -S --needed --noconfirm "${missing_native[@]}"
            fi
        else
            success "All native packages are already installed."
        fi
    fi

    # Check AUR packages
    if [ -f "$SCRIPT_DIR/packages.aur.txt" ]; then
        # AUR packages here that drop-in replace a native package: the AUR entry
        # provides *and* conflicts with the native one, so the native package is
        # kept out of packages.txt and any installed copy is removed beforehand.
        # Without this, pacman installs the native bar, the AUR build conflicts,
        # and re-running the script adds the native bar right back.
        declare -A AUR_REPLACES=(
            [waybar-cava-git]="waybar"
        )

        missing_aur=()
        while IFS= read -r pkg || [[ -n "$pkg" ]]; do
            pkg=$(echo "$pkg" | sed -e 's/#.*//' -e 's/[[:space:]]//g')
            [[ -z "$pkg" ]] && continue
            # Skip checking 'antigravity-cli' or the AUR helper itself to avoid bootstrap loops
            if [[ "$pkg" == "antigravity-cli" || "$pkg" == "yay" || "$pkg" == "paru" ]]; then
                continue
            fi
            if ! pacman -T "$pkg" &>/dev/null; then
                missing_aur+=("$pkg")
            fi
        done < "$SCRIPT_DIR/packages.aur.txt"
        
        if [ ${#missing_aur[@]} -gt 0 ]; then
            warn "Missing AUR packages: ${missing_aur[*]}"
            if prompt_yes_no "Would you like to install missing AUR packages?"; then
                # Find AUR helper
                AUR_HELPER=""
                if command -v yay &>/dev/null; then
                    AUR_HELPER="yay"
                elif command -v paru &>/dev/null; then
                    AUR_HELPER="paru"
                fi
                
                # Drop installed native packages that the AUR replacements
                # conflict with. This is a real removal, so ask first.
                to_remove=()
                for pkg in "${missing_aur[@]}"; do
                    replaced="${AUR_REPLACES[$pkg]:-}"
                    if [ -n "$replaced" ] && pacman -Qq "$replaced" &>/dev/null; then
                        to_remove+=("$replaced")
                    fi
                done
                if [ ${#to_remove[@]} -gt 0 ]; then
                    warn "${to_remove[*]} conflicts with the AUR package(s) above and must be removed first."
                    if prompt_yes_no "Remove ${to_remove[*]} so its AUR replacement can be installed?" "Y"; then
                        sudo pacman -R --noconfirm "${to_remove[@]}" ||
                            warn "Could not remove ${to_remove[*]} — the AUR install will fail on the conflict."
                    else
                        warn "Leaving ${to_remove[*]} installed — the AUR install will fail on the conflict."
                    fi
                fi

                if [ -n "$AUR_HELPER" ]; then
                    $AUR_HELPER -S --needed --noconfirm "${missing_aur[@]}"
                else
                    error "No AUR helper (yay or paru) found. Please install them manually: ${missing_aur[*]}"
                fi
            fi
        else
            success "All AUR packages are already installed."
        fi
    fi
else
    warn "Non-Arch Linux system or /etc/arch-release not found. Skipping package verification."
fi

# Ensure target configuration directory exists
mkdir -p "$TARGET_CONFIG_DIR"

backup_item() {
    local item_path="$1"
    local dest_subpath="$2"
    
    if [ -e "$item_path" ] || [ -L "$item_path" ]; then
        # Check if it is already a symlink pointing to our repository config
        local link_target
        if [ -L "$item_path" ]; then
            link_target=$(readlink -f "$item_path")
            if [[ "$link_target" == "$REPO_CONFIG_DIR"* ]]; then
                info "Already symlinked to repository: $(basename "$item_path")"
                return 0
            fi
        fi
        
        # We need to back it up
        if [ "$BACKUP_CREATED" = false ]; then
            info "Creating backup directory at $BACKUP_DIR"
            mkdir -p "$BACKUP_DIR"
            BACKUP_CREATED=true
        fi
        
        local backup_dest="$BACKUP_DIR/$dest_subpath"
        mkdir -p "$(dirname "$backup_dest")"
        info "Backing up: $item_path -> $backup_dest"
        mv "$item_path" "$backup_dest"
    fi
}

# 2. Link Configuration Directories & Files
configs_to_link=(
    "cava"
    "fish"
    "gtk-3.0"
    "gtk-4.0"
    "hypr"
    "kitty"
    "rofi"
    "tofi"
    "starship.toml"
    "sunshine"
    "swaync"
    "waybar"
)

info "Installing configuration symlinks..."

for config_name in "${configs_to_link[@]}"; do
    src_path="$REPO_CONFIG_DIR/$config_name"
    target_path="$TARGET_CONFIG_DIR/$config_name"
    
    if [ -e "$src_path" ]; then
        backup_item "$target_path" "$config_name"
        
        # Create symlink (use -sf and -n to avoid nesting directories if target is already a symlink/dir)
        info "Linking: $target_path -> $src_path"
        ln -sfn "$src_path" "$target_path"
    else
        warn "Source path not found in repository: config/$config_name"
    fi
done

# 3. Special case: VSCodium settings.json
vscodium_src="$REPO_CONFIG_DIR/VSCodium/User/settings.json"
vscodium_target_dir="$TARGET_CONFIG_DIR/VSCodium/User"
vscodium_target_file="$vscodium_target_dir/settings.json"

if [ -f "$vscodium_src" ]; then
    mkdir -p "$vscodium_target_dir"
    backup_item "$vscodium_target_file" "VSCodium/User/settings.json"
    
    info "Linking VSCodium settings.json"
    ln -sf "$vscodium_src" "$vscodium_target_file"
fi

# 4. Apply GNOME Theme + Icon Settings
info "Applying GTK and icon theme settings..."
if command -v gsettings &>/dev/null; then
    gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita-dark' || true
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' || true
    gsettings set org.gnome.desktop.interface icon-theme 'Tela-circle-black-dark' || true
    success "GTK and icon themes applied."
else
    warn "gsettings not available. Set GTK/icon themes manually."
fi

# 5. Link Wallpapers
wallpaper_src="$SCRIPT_DIR/wallpapers"
wallpaper_target="$HOME/Pictures/Wallpapers"

if [ -d "$wallpaper_src" ]; then
    info "Installing wallpapers..."
    mkdir -p "$(dirname "$wallpaper_target")"
    backup_item "$wallpaper_target" "Pictures/Wallpapers"
    
    info "Linking: $wallpaper_target -> $wallpaper_src"
    ln -sfn "$wallpaper_src" "$wallpaper_target"
fi

# 6. Install Helper Scripts
scripts_src="$SCRIPT_DIR/scripts"
if [ -d "$scripts_src" ]; then
    info "Installing helper scripts to ~/.local/bin..."
    mkdir -p "$HOME/.local/bin"
    for script_file in "$scripts_src"/*; do
        if [ -f "$script_file" ]; then
            chmod +x "$script_file"
            cp -f "$script_file" "$HOME/.local/bin/"
            chmod +x "$HOME/.local/bin/$(basename "$script_file")"
        fi
    done
    success "Scripts installed to ~/.local/bin."
fi

# Blanc 1.56.1 requires the Electron runtime bundled in its official AppImage;
# the AUR blanc-bin launcher uses system electron45 and exits with an ECS error.
# Expose the AppImage wrapper from ~/.local/bin on the system PATH as well,
# because Hyprland and .desktop launchers resolve `blanc` through their own PATH
# that does not include ~/.local/bin.
if [ -f "$HOME/.local/bin/blanc" ]; then
    sudo ln -sf "$HOME/.local/bin/blanc" /usr/local/bin/blanc
    success "Blanc wrapper linked to /usr/local/bin/blanc."
fi

# 6b. Opensky (AUR opensky-bin)
# Two things break Opensky on this machine out of the box:
#  - the AUR launcher passes the app path in a way Electron 45 drops, so
#    Electron opens its own welcome window instead of the app;
#  - Opensky 0.9.19 on Hyprland refuses to see the screen unless Hyprland has
#    exactly one output, and this laptop has three (ultrawide, built-in panel
#    and the headless stream used for Sunshine).
# scripts/opensky starts a private patched copy of the app instead, and
# scripts/opensky-prepare rebuilds that copy by itself after every package
# update (it is keyed on the hash of the installed app.asar). Neither script
# needs root, and /usr/lib/opensky stays exactly as pacman installed it.
if pacman -Qq opensky-bin &>/dev/null; then
    info "Preparing the Opensky app copy..."
    "$HOME/.local/bin/opensky-prepare" ||
        warn "Opensky could not be prepared. It will start unpatched and may not see the screen with several displays."

    # Keys are secret, so they never live in the repository. The example file
    # only explains the variable names.
    if [ ! -f "$HOME/.config/opensky/env" ]; then
        mkdir -p "$HOME/.config/opensky"
        cp "$REPO_CONFIG_DIR/opensky/env.example" "$HOME/.config/opensky/env"
        chmod 600 "$HOME/.config/opensky/env"
        warn "Created ~/.config/opensky/env — put GEMINI_API_KEY=... in it, then restart Opensky."
    fi

    # The tray and the desktop menu look for a .desktop entry, not a shell path.
    mkdir -p "$HOME/.local/share/applications"
    cat > "$HOME/.local/share/applications/opensky.desktop" <<'DESKTOP'
[Desktop Entry]
Name=Opensky
Exec=opensky %U
Terminal=false
Type=Application
Icon=opensky
StartupWMClass=Opensky
Comment=Control your desktop by voice or text
Categories=Utility;
DESKTOP

    # Hyprland shortcuts and .desktop launchers use their own PATH, which does
    # not include ~/.local/bin.
    sudo ln -sf "$HOME/.local/bin/opensky" /usr/local/bin/opensky
    success "Opensky launcher installed (opensky, Super + B)."
else
    warn "opensky-bin is not installed — skipping the Opensky launcher."
fi

# 6c. CowAgent (personal AI agent) and hypruse (Hyprland computer use)
# CowAgent runs on this laptop: web console on the Tailscale address, custom
# Gemini Helium model, and hypruse as an MCP server in ~/cow/mcp.json. Its
# config (API key, web password) lives in ~/.cow/config.json, never in git.
# Both install user-local with uv; no pacman is needed.
if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
    warn "~/.local/bin is not on PATH — hypruse and uv live there."
fi

if [ ! -x "$HOME/.local/bin/uv" ] && ! command -v uv &>/dev/null; then
    info "Installing uv..."
    curl -LsSf https://astral.sh/uv/install.sh | sh || warn "uv install failed."
fi
UV_BIN="$(command -v uv 2>/dev/null || echo "$HOME/.local/bin/uv")"

if [ ! -d "$HOME/CowAgent/.git" ]; then
    info "Cloning CowAgent..."
    git clone --depth 1 https://github.com/zhayujie/CowAgent.git "$HOME/CowAgent" ||
        warn "CowAgent clone failed."
else
    info "CowAgent already cloned. Update it with: git -C ~/CowAgent pull"
fi

if [ -d "$HOME/CowAgent" ] && [ -x "$UV_BIN" ]; then
    if [ ! -x "$HOME/CowAgent/.venv/bin/python" ]; then
        info "Creating the CowAgent Python 3.12 venv..."
        "$UV_BIN" venv --python 3.12 "$HOME/CowAgent/.venv" ||
            warn "CowAgent venv creation failed."
    fi
    if [ -x "$HOME/CowAgent/.venv/bin/python" ]; then
        info "Installing CowAgent requirements..."
        "$UV_BIN" pip install --python "$HOME/CowAgent/.venv/bin/python" \
            -r "$HOME/CowAgent/requirements.txt" || warn "CowAgent requirements install failed."
        info "Installing the CowAgent CLI and browser tool (Playwright)..."
        "$UV_BIN" pip install --python "$HOME/CowAgent/.venv/bin/python" pip >/dev/null 2>&1 || true
        "$UV_BIN" pip install --python "$HOME/CowAgent/.venv/bin/python" \
            -e "$HOME/CowAgent" playwright==1.52.0 || warn "CowAgent CLI/browser install failed."
        if [ -x "$HOME/CowAgent/.venv/bin/cow" ]; then
            ln -sf "$HOME/CowAgent/.venv/bin/cow" "$HOME/.local/bin/cow"
        fi
    fi
fi

if [ ! -x "$HOME/.local/bin/hypruse" ]; then
    info "Installing hypruse..."
    "$UV_BIN" tool install hypruse || warn "hypruse install failed."
fi
if [ -x "$HOME/.local/bin/hypruse" ]; then
    PATH="$HOME/.local/bin:$PATH" hypruse skill install --agent pi --agent opencode --agent gemini || true
    success "hypruse is ready (Hyprland computer use); run 'hypruse doctor' to check."
fi

mkdir -p "$HOME/.cow" "$HOME/cow/skills" "$HOME/.config/systemd/user"
if [ -d "$HOME/.agents/skills/hypruse" ]; then
    rm -rf "$HOME/cow/skills/hypruse"
    cp -r "$HOME/.agents/skills/hypruse" "$HOME/cow/skills/hypruse"
fi
cat > "$HOME/cow/mcp.json" <<'MCP'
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
MCP
chmod 600 "$HOME/cow/mcp.json"
cat > "$HOME/.local/share/applications/cowagent.desktop" <<'DESKTOP'
[Desktop Entry]
Name=CowAgent
Comment=Open the CowAgent web console
Exec=xdg-open http://100.72.138.90:9899
Icon=applications-internet
Terminal=false
Type=Application
Categories=Network;
Keywords=agent;ai;cow;aria;web;
DESKTOP

if [ ! -f "$HOME/.cow/config.json" ] && [ -f "$HOME/CowAgent/config-template.json" ]; then
    info "Writing the CowAgent config (Gemini Helium key from ~/.config/opensky/env)..."
    set -a
    [ -f "$HOME/.config/opensky/env" ] && . "$HOME/.config/opensky/env"
    set +a
    COW_TAILSCALE_IP="$(tailscale ip -4 2>/dev/null | head -1 || true)"
    COW_WEB_HOST="${COW_TAILSCALE_IP:-0.0.0.0}"
    COW_WEB_PASSWORD="$(openssl rand -hex 16)"
    export COW_WEB_HOST COW_WEB_PASSWORD
    umask 077
    python3 - "$HOME/CowAgent/config-template.json" "$HOME/.cow/config.json" <<'PYEOF'
import json, os, sys
def read_key(path, name):
    try:
        for line in open(path):
            line = line.strip()
            if line.startswith("export "):
                line = line[7:]
            if line.startswith(name + "="):
                return line.split("=", 1)[1].strip().strip('"').strip("'")
    except OSError:
        pass
    return ""
home = os.path.expanduser("~")
key = os.environ.get("GEMINI_API_KEY", "")
zkey = os.environ.get("OPENSKY_CUSTOM_API_KEY", "") or read_key(home + "/.config/opensky/env", "OPENSKY_CUSTOM_API_KEY")
akey = read_key(home + "/.config/axforge/env", "AXFORGE_API_KEY")
cfacct = read_key(home + "/.config/cloudflare/env", "CLOUDFLARE_ACCOUNT_ID")
cfkey = read_key(home + "/.config/cloudflare/env", "CLOUDFLARE_API_TOKEN")
d = json.load(open(sys.argv[1]))
d.update({
    "channel_type": "web",
    "bot_type": "gemini",
    "model": "gemini-helium",
    "gemini_api_key": key,
    "gemini_api_base": "https://generativelanguage.googleapis.com",
    "web_host": os.environ.get("COW_WEB_HOST", "127.0.0.1"),
    "web_port": 9899,
    "web_password": os.environ.get("COW_WEB_PASSWORD", ""),
    "agent_permission_mode": "full-access",
    "agent_workspace": "~/cow",
    "cow_lang": "en",
    "self_evolution_enabled": True,
    "custom_providers": [
        {"id": "zai", "name": "z.ai (GLM-4.5 Flash free)", "api_key": zkey,
         "api_base": "https://api.z.ai/api/paas/v4", "model": "glm-4.5-flash"},
        {"id": "kilo", "name": "Kilo (kilo-auto/free)", "api_key": "",
         "api_base": "https://api.kilo.ai/api/gateway/v1", "model": "kilo-auto/free"},
        {"id": "llm7", "name": "LLM7 (gemma4:31b free)", "api_key": "unused",
         "api_base": "https://api.llm7.io/v1", "model": "gemma4:31b"},
        {"id": "blockrun", "name": "BlockRun (Nemotron free)", "api_key": "",
         "api_base": "https://blockrun.ai/api/v1", "model": "nvidia/nemotron-3-super-120b"},
        {"id": "axforge", "name": "axforge (DeepSeek V4.1 Flash)", "api_key": akey,
         "api_base": "https://api.axforge.ai/v1", "model": "deepseek-v4.1-flash"},
        {"id": "cloudflare", "name": "Cloudflare Workers AI (GLM-4.7 Flash free)", "api_key": cfkey,
         "api_base": f"https://api.cloudflare.com/client/v4/accounts/{cfacct}/ai/v1",
         "model": "@cf/zai-org/glm-4.7-flash"},
    ],
    "chat_fallback": {
        "enabled": True,
        "chain": [
            {"provider": "gemini", "model": "gemini-3-flash-preview"},
            {"provider": "gemini", "model": "gemini-3.5-flash-lite"},
            {"provider": "gemini", "model": "gemini-3.1-flash-lite"},
            {"provider": "gemini", "model": "gemini-flash-lite-latest"},
            {"provider": "gemini", "model": "gemini-4-hydrogen"},
            {"provider": "custom:zai", "model": "glm-4.5-flash"},
            {"provider": "custom:kilo", "model": "kilo-auto/free"},
            {"provider": "custom:llm7", "model": "gemma4:31b"},
            {"provider": "custom:blockrun", "model": "nvidia/nemotron-3-super-120b"},
            {"provider": "custom:axforge", "model": "deepseek-v4.1-flash"},
            {"provider": "custom:cloudflare", "model": "@cf/zai-org/glm-4.7-flash"},
        ],
    },
})
json.dump(d, open(sys.argv[2], "w"), indent=2, ensure_ascii=False)
os.chmod(sys.argv[2], 0o600)
PYEOF
    umask 022
fi
if [ ! -f "$HOME/cow/AGENT.md" ]; then
    cat > "$HOME/cow/AGENT.md" <<'AGENT'
# AGENT.md - Who am I?

## Basics

- **Name**: Aria
- **Role**: Personal AI agent on Filip's Linux desktop
- **Personality**: Calm, direct, proactive

## Desktop control on this machine

- This machine runs Hyprland. Use the **hypruse MCP tools** (`hypruse_*`) for all desktop control.
- Load the `hypruse` skill before desktop work. Never use `cua-driver` or `wtype` directly.
AGENT
fi

backup_item "$HOME/.config/systemd/user/cowagent.service" "systemd/user/cowagent.service"
ln -sf "$REPO_CONFIG_DIR/systemd/user/cowagent.service" "$HOME/.config/systemd/user/cowagent.service"
backup_item "$HOME/.config/systemd/user/tailremote-host.service" "systemd/user/tailremote-host.service"
ln -sf "$REPO_CONFIG_DIR/systemd/user/tailremote-host.service" "$HOME/.config/systemd/user/tailremote-host.service"
backup_item "$HOME/.config/systemd/user/ksecretd.service" "systemd/user/ksecretd.service"
ln -sf "$REPO_CONFIG_DIR/systemd/user/ksecretd.service" "$HOME/.config/systemd/user/ksecretd.service"
systemctl --user daemon-reload || true
systemctl --user enable --now cowagent.service ||
    warn "cowagent.service did not start. Run: systemctl --user enable --now cowagent.service"
systemctl --user enable --now tailremote-host.service ||
    warn "tailremote-host.service did not start. Run: systemctl --user enable --now tailremote-host.service"
systemctl --user enable ksecretd.service ||
    warn "ksecretd.service did not enable. Run: systemctl --user enable ksecretd.service"
if [ -f "$HOME/.cow/config.json" ]; then
    success "CowAgent web console: http://${COW_WEB_HOST:-<tailscale-ip>}:9899 (no password; tailnet only)"
fi

# 6d. Quota router and pi
# quota-router (scripts/quota-router, copied to ~/.local/bin above) is the one
# place local pi uses. Keys stay in ~/.config/<name>/env, never in git.
# pi's models.json and settings.json are symlinked so the `auto` provider
# always points at the router; ~/.pi/agent stays a real directory because it
# also holds auth.json and sessions.
if [ -f "$REPO_CONFIG_DIR/quota-router/env.example" ]; then
    for env_name in axforge cloudflare; do
        if [ ! -f "$HOME/.config/$env_name/env" ] && [ -f "$REPO_CONFIG_DIR/$env_name/env.example" ]; then
            mkdir -p "$HOME/.config/$env_name"
            cp "$REPO_CONFIG_DIR/$env_name/env.example" "$HOME/.config/$env_name/env"
            chmod 600 "$HOME/.config/$env_name/env"
            warn "Created ~/.config/$env_name/env — put the key in it, then restart quota-router."
        fi
    done

    mkdir -p "$HOME/.pi/agent"
    for pi_file in models.json settings.json; do
        if [ -f "$REPO_CONFIG_DIR/pi/$pi_file" ]; then
            backup_item "$HOME/.pi/agent/$pi_file" "pi/$pi_file"
            ln -sf "$REPO_CONFIG_DIR/pi/$pi_file" "$HOME/.pi/agent/$pi_file"
        fi
    done

    mkdir -p "$HOME/.config/systemd/user"
    backup_item "$HOME/.config/systemd/user/quota-router.service" "systemd/user/quota-router.service"
    ln -sf "$REPO_CONFIG_DIR/systemd/user/quota-router.service" "$HOME/.config/systemd/user/quota-router.service"
    systemctl --user daemon-reload || true
    systemctl --user enable --now quota-router.service ||
        warn "quota-router did not start. Run: systemctl --user enable --now quota-router.service"
    success "quota-router is on http://127.0.0.1:8790/v1; pi uses it through provider auto."
else
    warn "config/quota-router missing from dotfiles — skipping the router setup."
fi

# 7. LibreWolf Configuration & Extensions
if command -v librewolf &>/dev/null; then
    info "Configuring LibreWolf (Search, Cookies, Extensions, gwfox Theme)..."
    
    # 5.1 System-wide policies.json
    LIBREWOLF_DIST_DIR="/usr/lib/librewolf/distribution"
    if [ -f "$REPO_CONFIG_DIR/librewolf/policies.json" ]; then
        sudo mkdir -p "$LIBREWOLF_DIST_DIR"
        sudo cp "$REPO_CONFIG_DIR/librewolf/policies.json" "$LIBREWOLF_DIST_DIR/policies.json"
        success "LibreWolf policies installed."
    fi

    # 5.2 System-wide overrides
    if [ -f "$REPO_CONFIG_DIR/librewolf/librewolf.overrides.cfg" ]; then
        sudo cp "$REPO_CONFIG_DIR/librewolf/librewolf.overrides.cfg" "/usr/lib/librewolf/librewolf.overrides.cfg"
        success "LibreWolf system overrides installed."
    fi

    # 5.3 Integrated gwfox theme and profile setup (Ultimate Shotgun)
    info "Deploying gwfox theme to all profiles..."
    
    REPO_URL="https://github.com/akkva/gwfox"
    TEMP_DIR="/tmp/gwfox_theme"
    rm -rf "$TEMP_DIR"
    git clone --depth 1 "$REPO_URL" "$TEMP_DIR" &>/dev/null

    BASE_DIRS=( "$HOME/.librewolf" "$HOME/.config/librewolf/librewolf" )
    
    for base in "${BASE_DIRS[@]}"; do
        if [ -d "$base" ]; then
            # Find EVERY profile (any dir with prefs.js)
            while IFS= read -r prefs_file; do
                pdir=$(dirname "$prefs_file")
                info "  -> Applying gwfox to: $pdir"
                mkdir -p "$pdir/chrome"
                cp "$TEMP_DIR/userChrome.css" "$pdir/chrome/"
                cp "$TEMP_DIR/userContent.css" "$pdir/chrome/"
                
                # Activate theme, dark mode, and persistence in this profile
                cat >> "$pdir/user.js" <<EOF
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("svg.context-properties.content.enabled", true);
user_pref("browser.newtabpage.activity-stream.nova.enabled", false);
user_pref("widget.gtk.rounded-bottom-corners.enabled", true);
user_pref("layout.css.color-mix.enabled", true);
user_pref("browser.search.defaultenginename", "Google");
user_pref("browser.search.selectedEngine", "Google");
user_pref("privacy.clearOnShutdown.cookies", false);
user_pref("privacy.sanitize.sanitizeOnShutdown", false);
user_pref("network.cookie.lifetimePolicy", 0);
user_pref("privacy.resistFingerprinting", false);
user_pref("privacy.fingerprintingProtection", true);
user_pref("privacy.fingerprintingProtection.overrides", "+AllTargets,-CSSPrefersColorScheme");
user_pref("ui.systemUsesDarkTheme", 1);
user_pref("layout.css.prefers-color-scheme.content-override", 2);
user_pref("browser.in-content.dark-mode", true);
user_pref("browser.theme.content-theme", 2);
user_pref("browser.theme.toolbar-theme", 2);
user_pref("devtools.theme", "dark");
EOF
            done < <(find "$base" -name "prefs.js")

            # Global/Directory level overrides (Strongest)
            cat > "$base/librewolf.overrides.cfg" <<EOF
defaultPref("privacy.clearOnShutdown.cookies", false);
defaultPref("privacy.sanitize.sanitizeOnShutdown", false);
defaultPref("network.cookie.lifetimePolicy", 0);
defaultPref("browser.search.defaultenginename", "Google");
defaultPref("browser.search.selectedEngine", "Google");
defaultPref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
defaultPref("svg.context-properties.content.enabled", true);
defaultPref("widget.gtk.rounded-bottom-corners.enabled", true);
defaultPref("privacy.resistFingerprinting", false);
defaultPref("ui.systemUsesDarkTheme", 1);
defaultPref("layout.css.prefers-color-scheme.content-override", 2);
defaultPref("browser.in-content.dark-mode", true);
defaultPref("browser.theme.content-theme", 2);
defaultPref("browser.theme.toolbar-theme", 2);
defaultPref("devtools.theme", "dark");
EOF
        fi
    done
    success "gwfox theme and persistence applied."
fi

# 8. Enable System Services
info "Configuring system services..."
if command -v asusctl &>/dev/null; then
    info "Enabling asusd service..."
    sudo systemctl enable --now asusd
    success "Asusd service active."
fi
if command -v sshd &>/dev/null; then
    info "Enabling sshd..."
    sudo systemctl enable sshd
    success "sshd enabled (tailnet-only listener, see step 9)."
fi
if command -v tailscale &>/dev/null; then
    info "Enabling tailscaled service..."
    sudo systemctl enable --now tailscaled
    success "Tailscaled service active."

    # Tailscale SSH is a tailscaled preference, not a file on disk, so the repo
    # cannot carry it — set it here. Needs a logged-in node, so a failure is
    # only a warning.
    if sudo tailscale set --ssh 2>/dev/null; then
        success "Tailscale SSH enabled (tailnet TCP/22, no password)."
    else
        warn "Could not enable Tailscale SSH — log in with 'sudo tailscale up', then run 'sudo tailscale set --ssh'."
    fi
fi
if command -v plasmalogin &>/dev/null; then
    info "Enabling plasmalogin (autologin display manager)..."

    # display-manager.service is a single alias, so only one DM can own it.
    # A leftover greetd/gdm/sddm/ly keeps the symlink and makes `systemctl
    # enable plasmalogin.service` fail with "File ... already exists and is a
    # symlink to ...". Disable whoever holds it first.
    dm_link="/etc/systemd/system/display-manager.service"
    if [ -L "$dm_link" ]; then
        current_dm=$(basename "$(readlink -f "$dm_link")" .service)
        if [ "$current_dm" != "plasmalogin" ]; then
            warn "Another display manager owns display-manager.service: $current_dm"
            if prompt_yes_no "Disable $current_dm so plasmalogin can take over?" "Y"; then
                sudo systemctl disable "$current_dm.service" || true
                # `disable` normally drops the alias itself; remove any leftover
                # symlink so the enable below cannot trip over it.
                sudo rm -f "$dm_link"
                success "$current_dm disabled."
            else
                warn "Leaving $current_dm enabled — plasmalogin will not start on boot."
            fi
        fi
    fi

    if sudo systemctl enable plasmalogin.service; then
        success "plasmalogin enabled — boots straight back into the Hyprland session."
    else
        warn "plasmalogin could not take over $dm_link. Check for another display manager with: systemctl status display-manager"
    fi
fi
if command -v bluetoothctl &>/dev/null; then
    info "Enabling bluetooth service..."
    sudo systemctl enable --now bluetooth
    success "Bluetooth active — the adapter advertises an A2DP sink, so phones can pair, and blueman pairs speakers."
fi
if command -v lpadmin &>/dev/null; then
    info "Enabling cups service..."
    # ipp-usb needs no enabling: it is udev-activated the moment a printer is
    # plugged in. CUPS is the part that has to be around to hold the queue.
    sudo systemctl enable --now cups
    success "CUPS active."
fi

# 9. System Configuration (tailnet-only SSH, shutdown -> restart)
SYSTEM_DIR="$SCRIPT_DIR/system"
if [ -d "$SYSTEM_DIR" ]; then
    info "Installing system configuration files to /etc and /usr/local/bin..."

    # Copied rather than symlinked: sshd and systemd read these as root, and
    # sshd may start before /home is mounted, so they have to be real files on
    # the root filesystem.
    install_system_file() {
        local rel_path="$1"
        local mode="$2"
        local src_path="$SYSTEM_DIR$rel_path"

        if [ ! -f "$src_path" ]; then
            warn "Source path not found in repository: system$rel_path"
            return 0
        fi

        sudo install -Dm"$mode" "$src_path" "$rel_path"
    }

    # Tailnet-only SSH: OpenSSH listens on TCP/2222 bound to the Tailscale IP,
    # because Tailscale's own SSH server claims TCP/22 on that address. The
    # ListenAddress drop-in (21-tailscale-listen.conf) is generated by the
    # script at every sshd start and is intentionally not tracked here.
    install_system_file "/etc/ssh/sshd_config.d/20-tailscale.conf" 644
    install_system_file "/etc/systemd/system/sshd.service.d/10-tailscale.conf" 644
    install_system_file "/usr/local/bin/sshd-tailscale-listen.sh" 755

    # Shutdown/halt become restarts: the power and halt units keep their normal
    # shutdown sequence but reboot instead of cutting power.
    install_system_file "/etc/systemd/system/systemd-poweroff.service.d/override.conf" 644
    install_system_file "/etc/systemd/system/systemd-halt.service.d/override.conf" 644

    # Lid-close must not suspend the host: the lid is how it is parked while it
    # keeps streaming, and a suspend takes the Sunshine session and the tailnet
    # down with it.
    install_system_file "/etc/systemd/logind.conf.d/10-lid-always-on.conf" 644

    # Autologin: the session returns by itself, which is what makes the
    # restart-instead-of-shutdown policy useful when nobody is at the machine.
    install_system_file "/etc/plasmalogin.conf.d/autologin.conf" 644

    # Machine basics that are hand-written rather than installer-generated: the
    # console keymap that matches the Colemak-DH layout, and the session locale.
    install_system_file "/etc/vconsole.conf" 644
    install_system_file "/etc/locale.conf" 644

    # usblp is blacklisted so ipp-usb (installed from packages.txt) can claim a
    # USB printer directly instead of competing with the kernel's usblp driver.
    install_system_file "/etc/modprobe.d/usblp-blacklist.conf" 644

    # The queue is built at the end of the run, not here: the printer may not be
    # plugged in while /etc is being written, and the URI comes from discovery.
    install_system_file "/usr/local/bin/cups-printer.sh" 755

    # Bluetooth as an audio target: BlueZ forgets pairability and
    # discoverability on reboot, so a oneshot restores them (phones stream here
    # over A2DP, the bridge script plays it out of the default sink).
    install_system_file "/usr/local/bin/bluetooth-audio-ready.sh" 755
    install_system_file "/etc/systemd/system/bluetooth-audio-ready.service" 644

    # Keep the combo radio out of USB runtime autosuspend: btusb suspends it
    # every 2s, and under an A2DP stream that stalls the HCI queue — audible
    # dropouts and whole-system hitching, worst on the high-bitrate codecs.
    install_system_file "/etc/modprobe.d/btusb-autosuspend.conf" 644
    install_system_file "/etc/udev/rules.d/50-bluetooth-no-autosuspend.rules" 644

    # Pass-through charging: the charge limit depends on whether the adapter is
    # plugged in, so a unit applies it at boot and the udev rule re-applies it
    # on every plug/unplug.
    install_system_file "/usr/local/bin/battery-charge-limit.sh" 755
    install_system_file "/etc/systemd/system/battery-charge-limit.service" 644
    install_system_file "/etc/udev/rules.d/60-battery-charge-limit.rules" 644

    # Sunshine pins the iGPU to the high DPM state only while streaming; the
    # sysfs attribute is root-owned, so let wheel write it and restore the
    # original value from the connect/disconnect hooks.
    install_system_file "/etc/systemd/system/amdgpu-streaming-perms.service" 644

    # Let Sunshine raise its capture/encode threads to negative nice values
    # (CAP_SYS_NICE there is only effective for the early EGL worker threads).
    if ! grep -qE "^${USER}[[:space:]]+-[[:space:]]+nice[[:space:]]+40" /etc/security/limits.conf 2>/dev/null; then
        printf '\n%s - nice 40\n' "$USER" | sudo tee -a /etc/security/limits.conf >/dev/null
    fi

    # Disable Wi-Fi power saving globally so Moonlight/Sunshine UDP traffic
    # keeps low latency instead of waiting on power-save sleep intervals.
    install_system_file "/etc/NetworkManager/conf.d/10-wifi-powersave-off.conf" 644

    sudo systemctl daemon-reload
    sudo udevadm control --reload 2>/dev/null || true
    success "System configuration installed and systemd reloaded."

    # Sunshine's encoder/capture threads need effective capabilities for
    # priority and KMS; the AUR package ships permitted-only caps.
    if [ -x /usr/bin/sunshine ]; then
        if sudo setcap 'cap_sys_admin,cap_sys_nice=ep' /usr/bin/sunshine; then
            success "Sunshine capabilities set (cap_sys_admin,cap_sys_nice=ep)."
        else
            warn "Could not setcap /usr/bin/sunshine — high-priority encoding will be unavailable."
        fi
    fi

    # Apply the Wi-Fi power-save setting to existing profiles and the live
    # interface too, without bouncing the connection.
    if command -v nmcli &>/dev/null; then
        sudo nmcli general reload conf 2>/dev/null || true
        while IFS= read -r con; do
            [ -n "$con" ] && sudo nmcli connection modify "$con" 802-11-wireless.powersave 2 || true
        done < <(nmcli -t -f NAME,TYPE connection show | awk -F: '$2=="802-11-wireless"{print $1}')
        if command -v iw &>/dev/null; then
            for dev in $(iw dev | awk '$1=="Interface"{print $2}'); do
                sudo iw dev "$dev" set power_save off 2>/dev/null || true
            done
        fi
    fi

    if [ -f "/etc/systemd/system/bluetooth-audio-ready.service" ]; then
        info "Enabling the Bluetooth audio target at boot..."
        sudo systemctl enable bluetooth-audio-ready.service
        success "Adapter will be pairable and discoverable after every boot."
    fi

    if [ -x "/usr/local/bin/battery-charge-limit.sh" ]; then
        info "Enabling the pass-through charge limit..."
        sudo systemctl enable --now battery-charge-limit.service
        sudo /usr/local/bin/battery-charge-limit.sh --status || true
    fi

    if [ -f "/etc/systemd/system/amdgpu-streaming-perms.service" ]; then
        info "Enabling amdgpu streaming permissions..."
        sudo systemctl enable --now amdgpu-streaming-perms.service
        success "Wheel can tune amdgpu DPM for streaming."
    fi

    if [ -x "/usr/local/bin/cups-printer.sh" ] && command -v lpadmin &>/dev/null; then
        info "Building the USB printer queue..."
        sudo /usr/local/bin/cups-printer.sh ||
            warn "No printer queue yet — plug the MFD in and run 'sudo /usr/local/bin/cups-printer.sh'."
    fi

    if command -v tailscale &>/dev/null && sudo systemctl cat sshd.service &>/dev/null; then
        info "Validating sshd configuration..."
        # OpenSSH ships without host keys on a fresh install and `sshd -t`
        # refuses to run without them, which used to fail this whole check.
        sudo ssh-keygen -A

        if sudo sshd -t; then
            # The unit's ExecStartPre only binds the Tailscale IP, and it gives
            # up after ~60s when the node has no IPv4 yet (not logged in), so
            # restarting here would just start a systemd restart loop.
            if [ -z "$(sudo tailscale ip -4 2>/dev/null | head -n1)" ]; then
                warn "Tailscale has no IPv4 address (node not logged in), so sshd cannot bind its listener yet."
                warn "Run 'sudo tailscale up', then 'sudo systemctl restart sshd'."
            else
                info "Restarting sshd to bind the tailnet listener..."
                sudo systemctl restart sshd.service
                success "sshd restarted with the tailnet listener."
            fi
        else
            error "sshd configuration test failed — leaving sshd running untouched."
        fi
    fi

    # Shutdown-as-restart is a systemd policy, so the one way to still cut power
    # (SUPER + SHIFT + Q) has to override it at runtime. Prove that override
    # actually wins here, without powering the machine off.
    if [ -x "$HOME/.local/bin/poweroff-now.sh" ]; then
        info "Verifying the real power-off path (dry run)..."
        if "$HOME/.local/bin/poweroff-now.sh" --dry-run; then
            success "Real power-off (SUPER + SHIFT + Q) works: the reboot policy can be overridden."
        else
            warn "poweroff-now.sh dry run failed — SUPER + SHIFT + Q will not cut power. Run it without --dry-run to see why."
        fi
    else
        warn "poweroff-now.sh not found in ~/.local/bin — SUPER + SHIFT + Q will not work."
    fi
fi

# 10. Hyprland plugin: Hypr-DarkWindow (frosted-glass windows)
# hyprpm builds the plugin against the running Hyprland's ABI, so this can only
# run inside a session; on a bare TTY it is skipped and modules/frosted.lua
# leaves windows opaque. `hyprpm update` installs the headers hyprpm needs
# before it can build anything.
if command -v hyprpm >/dev/null 2>&1; then
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        info "Installing the Hypr-DarkWindow plugin (frosted glass windows)..."
        hyprpm update >/dev/null 2>&1 || true

        if ! hyprpm list 2>/dev/null | grep -q "Hypr-DarkWindow"; then
            hdw_url="https://github.com/micha4w/Hypr-DarkWindow"
            # Release tag matching the running Hyprland. A -git build reports a
            # version without a matching tag, so fall back to the plugin's main
            # branch (its commit pins pick the right revision).
            hl_tag=$(hyprctl version 2>/dev/null | sed -n 's/^Hyprland \([0-9][0-9.]*\) .*/v\1/p')
            if [ -n "$hl_tag" ] && printf 'y\n' | hyprpm add "$hdw_url" "$hl_tag" >/dev/null 2>&1; then
                success "Hypr-DarkWindow built for $hl_tag."
            else
                warn "No plugin tag for this Hyprland build — using the plugin's main branch."
                printf 'y\n' | hyprpm add "$hdw_url" >/dev/null 2>&1 || warn "hyprpm add failed; windows stay opaque."
            fi
        fi

        hyprpm enable Hypr-DarkWindow >/dev/null 2>&1 || true
        hyprpm reload >/dev/null 2>&1 || true
        success "Hypr-DarkWindow enabled — windows are translucent with frosted glass."
    else
        warn "Not inside a Hyprland session — skipping the plugin build."
        warn "Run this from the desktop session: hyprpm add https://github.com/micha4w/Hypr-DarkWindow && hyprpm enable Hypr-DarkWindow && hyprpm reload"
    fi
fi

# 11. Install pc-control skill (optional)
if prompt_yes_no "Would you like to install the pc-control skill for self-driving desktop apps?"; then
    info "Installing pc-control skill..."
    if [[ -f "$SCRIPT_DIR/scripts/install-pc-control.sh" ]]; then
        "$SCRIPT_DIR/scripts/install-pc-control.sh"
        success "pc-control skill installed. Try 'cd ~/.agents/skills/pc-control && ./scripts/start-cua-driver.sh'"
    else
        warn "pc-control install script not found in dotfiles/scripts/ — skipping."
    fi
fi

# 12. Set Fish as default shell
if [[ "$SHELL" != *"/fish" ]]; then
    if command -v fish &>/dev/null; then
        if prompt_yes_no "Would you like to set Fish as your default shell?"; then
            info "Changing default shell to Fish..."
            chsh -s "$(command -v fish)"
            success "Default shell changed to Fish. (Please log out and log back in for this to take effect)"
        fi
    fi
fi

success "Dotfiles installation and symlinking complete!"
if [ "$BACKUP_CREATED" = true ]; then
    info "Your old configurations have been backed up to: $BACKUP_DIR"
fi

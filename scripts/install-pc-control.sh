#!/bin/bash
# install-pc-control.sh — install the pc-control skill for self-driving desktop apps

set -euo pipefail

PC_CONTROL_DIR="$HOME/.agents/skills/pc-control"
CURL="curl -fsSL"

# ensure parent directories exist
mkdir -p "$HOME/.agents/skills"

# clone or update the skill
if [[ -d "$PC_CONTROL_DIR" ]]; then
    echo "pc-control skill already exists at $PC_CONTROL_DIR"
    echo "run 'rm -rf $PC_CONTROL_DIR' to force re-install"
    exit 0
fi

echo "Installing pc-control skill to $PC_CONTROL_DIR..."
git clone https://github.com/earendil-works/pc-control.git "$PC_CONTROL_DIR"

# make scripts executable
chmod +x "$PC_CONTROL_DIR/scripts/"*.mjs "$PC_CONTROL_DIR/scripts/"*.sh

# install cua-driver if not already present
if ! command -v ~/.local/bin/cua-driver >/dev/null 2>&1; then
    echo "Installing cua-driver..."
    mkdir -p "$HOME/.local/bin"
    $CURL -o "$HOME/.local/cua-driver.tar.gz" "https://github.com/cua-rs/cua-driver/releases/download/v0.34.0/cua-driver-linux-x86_64.tar.gz"
    tar -xzf "$HOME/.local/cua-driver.tar.gz" -C "$HOME/.local/bin"
    chmod +x "$HOME/.local/bin/cua-driver"
    rm "$HOME/.local/cua-driver.tar.gz"
fi

echo "pc-control skill installed successfully."
echo "To use: cd $PC_CONTROL_DIR && ./scripts/start-cua-driver.sh"
echo "Then try: node scripts/cua-tool.mjs get_accessibility_tree"
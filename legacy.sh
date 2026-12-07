#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/utils.sh
source "$SCRIPT_DIR/lib/utils.sh"

print_step "Bootstrap"
is_mac   && echo "  Platform: macOS"
is_linux && echo "  Platform: Linux"

# --- SSH ---
bash "$SCRIPT_DIR/scripts/ssh.sh"

# --- Dotfiles (must run before package managers to set ZDOTDIR) ---
bash "$SCRIPT_DIR/scripts/dotfiles.sh"

# --- Core: package managers ---
is_mac && bash "$SCRIPT_DIR/core/brew.sh"

# Make brew available for the rest of this session
if [[ -f /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -f /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

bash "$SCRIPT_DIR/core/mise.sh"

# --- Config ---
bash "$SCRIPT_DIR/scripts/git.sh"
is_mac && bash "$SCRIPT_DIR/scripts/brew.sh"
is_mac && bash "$SCRIPT_DIR/scripts/brew-maintenance.sh" setup
bash "$SCRIPT_DIR/scripts/mise.sh"

echo -e "\n${GREEN}${BOLD}Bootstrap complete.${RESET}"

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/utils.sh
source "$SCRIPT_DIR/../lib/utils.sh"

if ! is_mac; then
  print_warn "brew.sh is macOS only — skipping."
  exit 0
fi

require brew

print_step "Homebrew packages"

brew update

# --- CLI tools ---
CLI_TOOLS=(
  neovim
  fd
  fzf
  ripgrep
  zoxide
  gh
  wget
  tree
  bat
  git-delta
  eza
  tealdeer
  htop
  dust
  hyperfine
  lazygit
  age
  stow
)

for tool in "${CLI_TOOLS[@]}"; do
  if brew list --formula "$tool" &>/dev/null; then
    print_ok "$tool already installed"
  else
    brew install "$tool"
    print_ok "$tool installed"
  fi
done

# --- Casks ---
CASKS=(
  google-chrome
  zen-browser
  ghostty
  rectangle
  1password
  raycast
  istat-menus
)

print_step "Homebrew casks"

for cask in "${CASKS[@]}"; do
  if brew list --cask "$cask" &>/dev/null; then
    print_ok "$cask already installed"
  else
    brew install --cask "$cask"
    print_ok "$cask installed"
  fi
done

# --- Fonts ---
print_step "Fonts"


FONTS=(
  font-jetbrains-mono-nerd-font
)

for font in "${FONTS[@]}"; do
  if brew list --cask "$font" &>/dev/null; then
    print_ok "$font already installed"
  else
    brew install --cask "$font"
    print_ok "$font installed"
  fi
done

echo -e "\n${GREEN}${BOLD}Homebrew setup complete.${RESET}"

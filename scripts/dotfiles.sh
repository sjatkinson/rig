#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/utils.sh
source "$SCRIPT_DIR/../lib/utils.sh"

require git
require stow

print_step "Dotfiles setup"

clone_or_pull() {
  local repo="$1"
  local dest="$2"

  if [[ -d "$dest/.git" ]]; then
    print_ok "$(basename "$dest") exists — pulling latest"
    git -C "$dest" pull --ff-only
  else
    git clone "$repo" "$dest"
    print_ok "$(basename "$dest") cloned"
  fi
}

# --- Main dotfiles (stow) ---
DOTFILES="$HOME/.config/dotfiles"
clone_or_pull "git@github.com:sjatkinson/dotfiles.git" "$DOTFILES"

print_step "Stowing packages"
PACKAGES=(
  tmux
  ghostty
)
for pkg in "${PACKAGES[@]}"; do
  stow -d "$DOTFILES" -t "$HOME" --restow "$pkg"
  print_ok "$pkg"
done

# --- Zsh dotfiles ---
ZSH_DIR="$HOME/.config/zsh"
clone_or_pull "git@github.com:sjatkinson/zshdot.git" "$ZSH_DIR"

if [[ -f "$ZSH_DIR/Makefile" ]]; then
  make -C "$ZSH_DIR"
  print_ok "zsh symlinks installed"
else
  print_warn "No Makefile found in $ZSH_DIR — skipping zsh symlinks"
fi

# --- Nvim dotfiles ---
NVIM_DIR="$HOME/.config/nvim"
clone_or_pull "git@github.com:sjatkinson/nvimdot.git" "$NVIM_DIR"

echo -e "\n${GREEN}${BOLD}Dotfiles setup complete.${RESET}"

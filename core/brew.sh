#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/utils.sh
source "$SCRIPT_DIR/../lib/utils.sh"

if ! is_mac; then
  print_warn "Homebrew is macOS only — skipping."
  exit 0
fi

print_step "Homebrew installation"

if command -v brew &>/dev/null; then
  print_ok "Homebrew already installed — skipping"
  exit 0
fi

/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Add brew to PATH for current session
if [[ -f /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -f /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

# Add brew to shell profile if not already present
require_zdotdir
append_to_zsh_file "$ZDOTDIR/.zprofile" "brew shellenv" \
  'eval "$(/opt/homebrew/bin/brew shellenv zsh)"'

print_ok "Homebrew installed"

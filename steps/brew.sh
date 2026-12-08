#!/usr/bin/env bash
# Install everything in catalog/Brewfile. Never upgrades or removes:
# upgrades are `rig upgrade`, removals are deliberate.
set -euo pipefail
# shellcheck source=../lib/utils.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

load_brew_env
require brew

print_step "Homebrew packages"

BREWFILE="$RIG_DIR/catalog/Brewfile"

if brew bundle check --file="$BREWFILE" --no-upgrade &>/dev/null; then
  print_ok "Everything in the Brewfile is installed"
else
  brew bundle install --file="$BREWFILE" --no-upgrade
  print_ok "Brewfile installed"
fi

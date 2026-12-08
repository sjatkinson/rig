#!/usr/bin/env bash
# Point mise's global config at the catalog and install everything in it.
set -euo pipefail
# shellcheck source=../lib/utils.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

load_brew_env
require mise

print_step "mise"

CATALOG="$RIG_DIR/catalog/mise.toml"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/mise/config.toml"

mkdir -p "$(dirname "$CONFIG")"
if [[ "$(readlink "$CONFIG" 2>/dev/null)" == "$CATALOG" ]]; then
  print_ok "config.toml → catalog"
else
  if [[ -e "$CONFIG" || -L "$CONFIG" ]]; then
    backup="$CONFIG.bak.$(date +%Y%m%d%H%M%S)"
    mv "$CONFIG" "$backup"
    print_warn "Existing config moved to $backup"
  fi
  ln -s "$CATALOG" "$CONFIG"
  print_ok "Linked config.toml → catalog"
fi

mise install --yes
print_ok "Tools installed"
mise ls --current

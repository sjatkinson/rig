#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/utils.sh
source "$SCRIPT_DIR/../lib/utils.sh"

require mise

print_step "mise configuration"

# --- Shell activation ---
require_zdotdir
append_to_zsh_file "$ZDOTDIR/.zshrc" "mise activate" \
  'eval "$(mise activate zsh)"'
ZSHRC="$ZDOTDIR/.zshrc"

# --- Global tools ---
print_step "Installing global tools"

# Go — latest stable
mise install go@latest
mise use -g go@latest
print_ok "go $(mise exec go@latest -- go version | awk '{print $3}')"

# Zig — three versions
mise install zig@0.15.2
mise install zig@0.16.0
mise install zig@latest
mise use -g zig@latest
print_ok "zig 0.15.2, 0.16.0, latest installed — global default: latest"

# Node — latest LTS
mise install node@lts
mise use -g node@lts
print_ok "node $(mise exec node@lts -- node --version)"


# TODO (linux): add `mise install clang@latest && mise use -g clang@latest` here
# On Mac, Xcode CLT provides clang — no mise install needed.

echo -e "\n${GREEN}${BOLD}mise configuration complete.${RESET}"
echo -e "${YELLOW}  Restart your shell or run: source $ZSHRC${RESET}"

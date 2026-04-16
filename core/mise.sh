#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/utils.sh
source "$SCRIPT_DIR/../lib/utils.sh"

print_step "mise installation"

if command -v mise &>/dev/null; then
  print_ok "mise already installed — skipping"
  exit 0
fi

curl -fsSL https://mise.run | sh

# Add mise to PATH for remainder of this session
export PATH="$HOME/.local/bin:$PATH"

if ! command -v mise &>/dev/null; then
  print_error "mise installation failed"
  exit 1
fi

print_ok "mise $(mise --version) installed"

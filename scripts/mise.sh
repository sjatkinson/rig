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

# Go — latest stable + delve debugger (paired via go: backend so dlv version tracks go version)
mise install go@latest
mise use -g go@latest
mise install "go:github.com/go-delve/delve/cmd/dlv@latest"
mise use -g "go:github.com/go-delve/delve/cmd/dlv@latest"
print_ok "go $(mise exec go@latest -- go version | awk '{print $3}')"
print_ok "dlv $(mise exec go@latest -- dlv version 2>/dev/null | awk 'NR==1{print $NF}' || echo installed)"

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

# Playwright browser binaries — used by playwright-go in Go project tests
# playwright-go's playwright.Install() manages per-version binaries itself, but
# pre-installing chromium here avoids the download on first `go test` run.
# playwright install is idempotent: it skips if the correct version is cached.
mise exec node@lts -- npx -y playwright install chromium
print_ok "playwright chromium installed"

# TODO (linux): install system deps too: npx playwright install-deps chromium

# TODO (linux): add `mise install clang@latest && mise use -g clang@latest` here
# On Mac, Xcode CLT provides clang — no mise install needed.

echo -e "\n${GREEN}${BOLD}mise configuration complete.${RESET}"
echo -e "${YELLOW}  Restart your shell or run: source $ZSHRC${RESET}"

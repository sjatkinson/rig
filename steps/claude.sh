#!/usr/bin/env bash
# Install Claude Code with Anthropic's native installer. It updates itself, so
# rig only installs it when it's missing.
set -euo pipefail
# shellcheck source=../lib/utils.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

print_step "Claude Code"

CLAUDE="$HOME/.local/bin/claude"

if [[ ! -x "$CLAUDE" ]] && ! command -v claude >/dev/null 2>&1; then
  require curl
  curl -fsSL https://claude.ai/install.sh | bash
fi

if [[ -x "$CLAUDE" ]] || command -v claude >/dev/null 2>&1; then
  bin="$CLAUDE"; [[ -x "$bin" ]] || bin="$(command -v claude)"
  print_ok "Claude Code $("$bin" --version 2>/dev/null | cut -d' ' -f1)"
else
  print_error "Claude Code install failed (see above)"
  exit 1
fi

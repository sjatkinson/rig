#!/usr/bin/env bash
# Check the shell is wired up. The hooks themselves live in the zshdot repo
# (zprofile: brew shellenv, zshrc: mise activate) — rig only verifies them,
# so it never dirties a tracked dotfile.
set -euo pipefail
# shellcheck source=../lib/utils.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

print_step "Shell"
failed=0

if [[ -L "$HOME/.zshenv" || -f "$HOME/.zshenv" ]]; then
  print_ok "~/.zshenv present"
else
  print_warn "~/.zshenv missing — the zshdot 'make' setup should create it"
fi

require_zdotdir
print_ok "ZDOTDIR=$ZDOTDIR"

check_hook() {
  local file="$1" pattern="$2" what="$3"
  if grep -qF "$pattern" "$file" 2>/dev/null; then
    print_ok "$what ($(basename "$file"))"
  else
    print_warn "$what missing — add \`$pattern\` to zshdot's $(basename "$file")"
    failed=1
  fi
}

check_hook "$ZDOTDIR/.zprofile" "brew shellenv" "Homebrew on PATH"
check_hook "$ZDOTDIR/.zshrc"    "mise activate" "mise activated"

if [[ "$(dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null | awk '{print $2}')" == */zsh ]]; then
  print_ok "Login shell is zsh"
else
  print_warn "Login shell is not zsh — run: chsh -s /bin/zsh"
  failed=1
fi

[[ "$failed" == 0 ]]

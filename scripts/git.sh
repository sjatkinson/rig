#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/utils.sh
source "$SCRIPT_DIR/../lib/utils.sh"

require git

print_step "Git global configuration"

# --- Identity ---
if [[ "${1:-}" == "--prompt" ]]; then
  current_name="$(git config --global user.name 2>/dev/null || true)"
  current_email="$(git config --global user.email 2>/dev/null || true)"
  prompt GIT_NAME  "Full name"  "${current_name:-$IDENTITY_NAME}"
  prompt GIT_EMAIL "Email"      "${current_email:-$IDENTITY_EMAIL}"
else
  GIT_NAME="$IDENTITY_NAME"
  GIT_EMAIL="$IDENTITY_EMAIL"
fi

[[ -z "$GIT_NAME" ]]  && { print_error "Name cannot be empty.";  exit 1; }
[[ -z "$GIT_EMAIL" ]] && { print_error "Email cannot be empty."; exit 1; }

git config --global user.name  "$GIT_NAME"
git config --global user.email "$GIT_EMAIL"
print_ok "Identity: $GIT_NAME <$GIT_EMAIL>"

# --- Core ---
git config --global init.defaultBranch   main
git config --global core.autocrlf        false
git config --global core.editor          nvim
git config --global core.excludesfile    "$HOME/.gitignore_global"
if command -v less &>/dev/null; then
  git config --global core.pager "less -FRX"
  print_ok "Pager: less -FRX"
else
  print_warn "less not found — skipping pager config"
fi
git config --global fetch.prune          true
git config --global diff.algorithm       histogram
git config --global merge.conflictstyle  zdiff3
print_ok "Core settings"

# --- Push / pull ---
git config --global push.default         current
git config --global push.autoSetupRemote true
git config --global pull.rebase          true
git config --global rebase.autoStash     true
git config --global rebase.autoSquash    true
print_ok "Push/pull/rebase settings"

# --- Credential helper ---
if is_mac; then
  git config --global credential.helper osxkeychain
  print_ok "Credential helper: osxkeychain"
elif is_linux; then
  git config --global credential.helper store
  print_ok "Credential helper: store"
fi

# --- Aliases ---
git config --global alias.co    "checkout"
git config --global alias.st    "status -sb"
git config --global alias.lg    "log --oneline --graph --decorate --all"
git config --global alias.undo  "reset HEAD~1 --mixed"
git config --global alias.last  "log -1 HEAD"
git config --global alias.amend   "commit --amend --no-edit"
git config --global alias.unstage "restore --staged"
print_ok "Aliases: co, st, lg, undo, last, amend, unstage"

# --- Global gitignore ---
GITIGNORE_GLOBAL="$HOME/.gitignore_global"
if [[ ! -f "$GITIGNORE_GLOBAL" ]]; then
  cat > "$GITIGNORE_GLOBAL" <<'EOF'
# macOS
.DS_Store
.AppleDouble
.LSOverride

# Editor
.idea/
.vscode/
*.swp
*.swo
*~

# Environment
.env
.env.local
.env.*.local

# Logs / temp
*.log
*.tmp
EOF
  print_ok "Created ~/.gitignore_global"
else
  print_ok "~/.gitignore_global already exists — left unchanged"
fi

echo -e "\n${GREEN}${BOLD}Git global config complete.${RESET}"

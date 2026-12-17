#!/usr/bin/env bash
# Switch the rig and dotfiles repos from HTTPS to SSH remotes, once GitHub SSH
# auth works. Only $GITHUB_USER's repos; third-party clones (antidote) and
# local-path remotes (e.g. a Tart share) are left alone.
set -euo pipefail
# shellcheck source=../lib/utils.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

load_brew_env

print_step "Git remotes → SSH"

if [[ "${RIG_SKIP_SSH:-0}" == 1 ]]; then
  print_warn "RIG_SKIP_SSH=1 — keeping HTTPS remotes"
  exit 0
fi

# GitHub returns status 1 even on successful authentication (no shell access).
ssh_output="$(ssh -o BatchMode=yes -o ConnectTimeout=15 -T git@github.com 2>&1 || true)"
if ! grep -q "successfully authenticated" <<< "$ssh_output"; then
  print_warn "GitHub SSH auth not working — keeping HTTPS remotes"
  exit 0
fi

to_ssh() {
  local repo="$1" url
  [[ -d "$repo/.git" ]] || return 0
  url="$(git -C "$repo" remote get-url origin 2>/dev/null)" || return 0
  case "$url" in
    "https://github.com/$GITHUB_USER/"*)
      local path="${url#https://github.com/}"
      git -C "$repo" remote set-url origin "git@github.com:$path"
      print_ok "$(basename "$repo"): git@github.com:$path"
      ;;
    git@*) print_ok "$(basename "$repo"): already SSH" ;;
    *)     print_ok "$(basename "$repo"): $url (left as is)" ;;
  esac
}

to_ssh "$RIG_DIR"

while IFS='|' read -r url dest _ || [[ -n "$url" ]]; do
  url="${url// /}"
  [[ -z "$url" || "$url" == \#* ]] && continue
  dest="${dest// /}"; dest="${dest/#\~/$HOME}"
  to_ssh "$dest"
done < "$RIG_DIR/catalog/dotfiles.conf"

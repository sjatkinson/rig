#!/usr/bin/env bash
# Clone missing project repos without changing existing working copies.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

load_brew_env
require git
print_step "Project repositories"

trim() { local s="$1"; s="${s#"${s%%[![:space:]]*}"}"; echo "${s%"${s##*[![:space:]]}"}"; }
failed=0
while IFS='|' read -r url dest extra || [[ -n "$url" ]]; do
  url="$(trim "$url")"
  [[ -z "$url" || "$url" == \#* ]] && continue
  dest="$(trim "$dest")"; dest="${dest/#\~/$HOME}"
  if [[ -z "$dest" || "$dest" != /* || -n "$extra" ]]; then
    print_error "Invalid project entry: $url | $dest"
    failed=1
    continue
  fi
  if [[ -e "$dest/.git" ]] && git -C "$dest" rev-parse --git-dir >/dev/null 2>&1; then
    print_ok "$dest already cloned — left unchanged"
  elif [[ -e "$dest" || -L "$dest" ]]; then
    print_error "$dest exists but is not a Git working copy — move it aside and retry"
    failed=1
  elif mkdir -p "$(dirname "$dest")" && git clone -- "$url" "$dest"; then
    print_ok "$dest cloned"
  else
    print_error "Could not clone $url into $dest"
    failed=1
  fi
done < "$RIG_DIR/catalog/projects.conf"

if [[ "$failed" == 1 ]]; then
  print_error "Project repositories incomplete. Resolve the errors above and re-run rig apply."
  exit 1
fi

#!/usr/bin/env bash
# Clone or update every repo in catalog/dotfiles.conf, then run its setup.
set -euo pipefail
# shellcheck source=../lib/utils.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

load_brew_env
require git

print_step "Dotfiles"

CONF="$RIG_DIR/catalog/dotfiles.conf"

trim() { local s="$1"; s="${s#"${s%%[![:space:]]*}"}"; echo "${s%"${s##*[![:space:]]}"}"; }

clone_or_pull() {
  local url="$1" dest="$2" name
  name="$(basename "$dest")"

  if [[ -d "$dest/.git" ]]; then
    update_repo "$dest" || print_warn "$name left as is"
  elif [[ -e "$dest" ]]; then
    print_error "$dest exists but is not a git repo — move it aside and re-run"
    exit 1
  else
    mkdir -p "$(dirname "$dest")"
    git clone --quiet "$url" "$dest"
    print_ok "$name cloned"
  fi
}

run_setup() {
  local dest="$1" setup="$2" name pkg
  name="$(basename "$dest")"

  case "$setup" in
    none) ;;
    make)
      make -s -C "$dest"
      print_ok "$name: make"
      ;;
    stow:*)
      require stow
      local IFS=,
      # A missing package or a stow conflict skips that package, not the run.
      for pkg in ${setup#stow:}; do
        if [[ ! -d "$dest/$pkg" ]]; then
          print_warn "$name: no '$pkg' package in $dest (not pushed yet?) — skipped"
        elif stow -d "$dest" -t "$HOME" --restow "$pkg"; then
          print_ok "$name: stowed $pkg"
        else
          print_warn "$name: stow $pkg failed (see above) — skipped"
        fi
      done
      ;;
    *)
      print_error "Unknown setup '$setup' for $dest"
      exit 1
      ;;
  esac
}

while IFS='|' read -r url dest setup || [[ -n "$url" ]]; do
  url="$(trim "$url")"
  [[ -z "$url" || "$url" == \#* ]] && continue
  dest="$(trim "$dest")"; dest="${dest/#\~/$HOME}"
  setup="$(trim "${setup:-none}")"

  clone_or_pull "$url" "$dest"
  run_setup "$dest" "$setup"
done < "$CONF"

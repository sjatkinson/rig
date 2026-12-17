#!/usr/bin/env bash
# Run in the disposable VM through a fresh interactive login shell:
# zsh -lic 'bash ~/devel/rig/tests/verify-vm.sh'
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for tool in brew git mise go node python3 zig nvim rig tart claude tree-sitter; do
  command -v "$tool"
done
[[ "$(command -v git)" == "$(brew --prefix)/bin/git" ]]
[[ "${ZDOTDIR:-}" == "$HOME/.config/zsh" ]]
for path in "$HOME/.zshenv" "$HOME/.config/mise/config.toml" "$HOME/.config/rex" "$HOME/.config/ghostty" "$HOME/.tmux.conf"; do
  [[ -L "$path" && -e "$path" ]] || { echo "Missing or broken link: $path" >&2; exit 1; }
done
brew bundle check --file="$root/catalog/Brewfile" --no-upgrade
python3 -c 'import sys, venv, ensurepip; print(sys.version)'
/usr/bin/python3 "$root/lib/prefs.py" diff com.superlogical.rex "$root/catalog/prefs/com.superlogical.rex.json"
for job in com.bootstrap.brew-update com.bootstrap.brew-check; do
  launchctl print "gui/$(id -u)/$job" >/dev/null
done
printf 'PASS: tools, shell, links, packages, Python, Rex preferences and launch agents\n'

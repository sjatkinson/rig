#!/usr/bin/env bash
set -euo pipefail

if [[ -t 1 ]]; then
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  BOLD='\033[1m'
  RESET='\033[0m'
else
  RED='' GREEN='' YELLOW='' BOLD='' RESET=''
fi

is_mac()   { [[ "$(uname)" == "Darwin" ]]; }
is_linux() { [[ "$(uname)" == "Linux" ]]; }

# Single source of truth for identity — used by ssh.sh and git.sh
IDENTITY_NAME="Steven Atkinson"
IDENTITY_EMAIL="atkinson.steven@gmail.com"
GITHUB_USER="sjatkinson"   # only these repos get switched to SSH remotes

# Repo root, for scripts in steps/ and once/ (bin/rig exports it).
RIG_DIR="${RIG_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# Put Homebrew on PATH for this process (no-op if it isn't installed).
load_brew_env() {
  local b
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -x "$b" ]]; then eval "$("$b" shellenv)"; return 0; fi
  done
}

print_step()    { echo -e "\n${BOLD}==> $*${RESET}"; }
print_ok()      { echo -e "${GREEN}  ✓ $*${RESET}"; }
print_warn()    { echo -e "${YELLOW}  ! $*${RESET}"; }
print_error()   { echo -e "${RED}  ✗ $*${RESET}" >&2; }

require() {
  if ! command -v "$1" &>/dev/null; then
    print_error "$1 is required but not installed."
    exit 1
  fi
}

prompt() {
  local var_name="$1"
  local message="$2"
  local default="${3:-}"
  local prompt_str

  if [[ -n "$default" ]]; then
    prompt_str="$message [$default]: "
  else
    prompt_str="$message: "
  fi

  local value
  read -rp "$prompt_str" value </dev/tty
  if [[ -z "$value" && -n "$default" ]]; then
    value="$default"
  fi
  printf -v "$var_name" '%s' "$value"
}

require_zdotdir() {
  [[ -f "$HOME/.zshenv" ]] && source "$HOME/.zshenv"
  if [[ -z "${ZDOTDIR:-}" ]]; then
    print_error "ZDOTDIR is not set — dotfiles.sh must run before this script"
    exit 1
  fi
}

# append_to_zsh_file <file> <marker> <block>
# Appends <block> to <file> if <marker> is not already present. Idempotent.
append_to_zsh_file() {
  local file="$1" marker="$2" block="$3"
  if grep -qF "$marker" "$file" 2>/dev/null; then
    print_ok "$marker already in $(basename "$file")"
  else
    printf '\n%s\n' "$block" >> "$file"
    print_ok "Added $marker to $file"
  fi
}

prompt_yn() {
  local message="$1"
  local default="${2:-n}"
  local answer

  read -rp "$message [y/N]: " answer </dev/tty
  answer="${answer:-$default}"
  [[ "$answer" =~ ^[Yy]$ ]]
}

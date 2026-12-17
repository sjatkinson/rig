#!/usr/bin/env bash
# rig bootstrap — take a bare Mac to the point where `rig apply` can run.
#
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/sjatkinson/rig/main/bootstrap.sh)"
#
# Steps (each skipped if already done, so re-running is safe):
#   1. preflight     macOS, not root, admin user, cache sudo
#   2. clt           Xcode Command Line Tools (headless, via softwareupdate)
#   3. homebrew      official installer, non-interactive
#   4. clone         rig repo → $RIG_DIR (or fast-forward if present)
#   5. hand-off      rig apply, then SSH key, SSH remotes, launchd agents
#
# Environment:
#   RIG_REPO      clone source (default: GitHub). A local path works, e.g. a
#                 Tart share: RIG_REPO="/Volumes/My Shared Files/rig"
#   RIG_DIR       clone destination (default: ~/devel/rig)
#   RIG_BRANCH    branch to clone (default: main; useful for VM testing)
#   RIG_NO_APPLY  set to 1 to stop after cloning
#   RIG_SKIP_SSH  set to 1 to skip SSH key setup (test VMs)
#
# Self-contained on purpose: it runs before the repo (and lib/utils.sh) exists.
# Must stay compatible with macOS's /bin/bash 3.2.

set -euo pipefail

RIG_REPO="${RIG_REPO:-https://github.com/sjatkinson/rig.git}"
RIG_DIR="${RIG_DIR:-$HOME/devel/rig}"
RIG_BRANCH="${RIG_BRANCH:-main}"
RIG_NO_APPLY="${RIG_NO_APPLY:-0}"

# --- output -----------------------------------------------------------------

if [[ -t 1 ]]; then
  RED=$'\033[0;31m' GREEN=$'\033[0;32m' YELLOW=$'\033[1;33m' BOLD=$'\033[1m' RESET=$'\033[0m'
else
  RED='' GREEN='' YELLOW='' BOLD='' RESET=''
fi

step() { printf '\n%s==> %s%s\n' "$BOLD" "$*" "$RESET"; }
ok()   { printf '%s  ✓ %s%s\n' "$GREEN" "$*" "$RESET"; }
warn() { printf '%s  ! %s%s\n' "$YELLOW" "$*" "$RESET"; }
die()  { printf '%s  ✗ %s%s\n' "$RED" "$*" "$RESET" >&2; exit 1; }

cleanup() {
  if [[ -n "${CLT_MARKER:-}" ]]; then sudo rm -f "$CLT_MARKER" || true; fi
  if [[ -n "${SUDO_KEEPALIVE_PID:-}" ]]; then kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true; fi
}
trap cleanup EXIT

# --- 1. preflight -----------------------------------------------------------

preflight() {
  step "Preflight"

  [[ "$(uname -s)" == "Darwin" ]] || die "Only macOS is supported for now (got $(uname -s))."
  ok "macOS $(sw_vers -productVersion) ($(uname -m))"

  [[ "$EUID" -ne 0 ]] || die "Run as your normal user, not root. sudo is requested when needed."

  id -Gn | tr ' ' '\n' | grep -qx admin \
    || die "User '$(id -un)' is not an administrator; Homebrew needs an admin account."
  ok "User $(id -un) is an admin"

  # Only the CLT and Homebrew installs need sudo; skip the prompt on re-runs.
  if clt_installed && brew_bin >/dev/null; then
    ok "Command Line Tools and Homebrew present — sudo not needed"
    return
  fi

  # One password prompt up front, then keep the timestamp fresh so the
  # CLT and Homebrew steps can run unattended.
  echo "  sudo is needed for the Command Line Tools and Homebrew installs."
  sudo -v || die "Could not obtain sudo."
  ( while kill -0 "$$" 2>/dev/null; do sudo -n true; sleep 50; done ) 2>/dev/null &
  SUDO_KEEPALIVE_PID=$!
  ok "sudo cached"
}

# --- 2. Command Line Tools --------------------------------------------------

clt_installed() {
  local dir
  dir="$(xcode-select -p 2>/dev/null)" || return 1
  [[ -x "$dir/usr/bin/git" ]]
}

install_clt() {
  step "Xcode Command Line Tools"

  if clt_installed; then
    ok "Already installed ($(xcode-select -p))"
    return
  fi

  # This marker makes softwareupdate list the CLT package (same trick the
  # Homebrew installer uses); it avoids the GUI `xcode-select --install` dialog.
  local marker=/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
  sudo touch "$marker"
  CLT_MARKER="$marker"

  echo "  Looking up the Command Line Tools package (can take a minute)…"
  local label
  label="$(softwareupdate -l 2>/dev/null \
    | grep -E '^[[:space:]]*\* Label: Command Line Tools' \
    | sed -E 's/^[[:space:]]*\* Label: //' \
    | sort -V | tail -n1)" || label=""

  if [[ -n "$label" ]]; then
    echo "  Installing: $label"
    sudo softwareupdate -i "$label" --verbose || warn "Headless CLT installation failed; checking fallback."
  fi
  sudo rm -f "$marker"
  CLT_MARKER=""

  if ! clt_installed; then
    # Fallback: Apple's GUI installer. Wait for the user to finish it.
    warn "Headless install did not work — opening Apple's installer."
    xcode-select --install 2>/dev/null || true
    echo "  Finish the install in the dialog; waiting…"
    until clt_installed; do sleep 10; done
  fi

  ok "Installed ($(xcode-select -p))"
}

# --- 3. Homebrew ------------------------------------------------------------

brew_bin() {
  local b
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [[ -x "$b" ]] && { echo "$b"; return 0; }
  done
  return 1
}

install_homebrew() {
  step "Homebrew"

  local brew
  if brew="$(brew_bin)"; then
    ok "Already installed ($brew)"
  else
    BREW_INSTALLED_NOW=1
    NONINTERACTIVE=1 /bin/bash -c \
      "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    brew="$(brew_bin)" || die "Homebrew install finished but brew was not found."
    ok "Installed ($brew)"
  fi

  # PATH for the rest of this run only; persisting it is `rig apply`'s job.
  eval "$("$brew" shellenv)"
  ok "$(brew --version | head -n1)"
}

# --- 4. clone ---------------------------------------------------------------

clone_rig() {
  step "rig repo"

  # /usr/bin/git is Apple's shim; it works now that the CLT is installed.
  if [[ -d "$RIG_DIR/.git" ]]; then
    ok "Already cloned at $RIG_DIR"
    [[ "$(git -C "$RIG_DIR" branch --show-current)" == "$RIG_BRANCH" ]] \
      || die "$RIG_DIR is not on $RIG_BRANCH; select the intended branch or set RIG_BRANCH."
    # Same rules as update_repo in lib/utils.sh (bootstrap can't source it yet).
    local url out git_cmd=(git)
    url="$(git -C "$RIG_DIR" remote get-url origin)"
    [[ -d "$url" ]] && git_cmd=(git -c safe.directory='*')
    if [[ -n "$(git -C "$RIG_DIR" status --porcelain --untracked-files=no)" ]]; then
      git -C "$RIG_DIR" status --short --untracked-files=no | sed 's/^/      /'
      die "$RIG_DIR has uncommitted changes — commit, stash or discard them and re-run."
    fi
    if ! out="$("${git_cmd[@]}" -C "$RIG_DIR" pull --ff-only 2>&1)"; then
      printf '%s\n' "$out" | sed 's/^/      /'
      die "Could not fast-forward $RIG_DIR from $url."
    fi
    ok "Up to date with $url"
  elif [[ -e "$RIG_DIR" ]]; then
    die "$RIG_DIR exists but is not a git repo — move it aside and re-run."
  else
    local git_cmd=(git)
    # A local source (e.g. a Tart share owned by the host's uid) can trip git's
    # "dubious ownership" check.
    [[ -d "$RIG_REPO" ]] && git_cmd=(git -c safe.directory='*')
    mkdir -p "$(dirname "$RIG_DIR")"
    "${git_cmd[@]}" clone --quiet --branch "$RIG_BRANCH" "$RIG_REPO" "$RIG_DIR"
    ok "Cloned $RIG_REPO → $RIG_DIR"
  fi

  ok "At $(git -C "$RIG_DIR" log -1 --format='%h %s')"
}

# --- 5. hand-off ------------------------------------------------------------

hand_off() {
  local rig="$RIG_DIR/bin/rig"

  if [[ "$RIG_NO_APPLY" == "1" || ! -x "$rig" ]]; then
    step "Bootstrap stopped after clone"
    if [[ -x "$rig" ]]; then
      echo "  Next:  $rig apply"
    else
      echo "  ${YELLOW}No bin/rig in this checkout.${RESET}"
    fi
    return 0
  fi

  "$rig" apply --no-pull
  bash "$RIG_DIR/once/ssh.sh"
  bash "$RIG_DIR/once/remotes.sh"
  bash "$RIG_DIR/once/brew-maintenance.sh" setup

  step "Bootstrap complete"
  echo "  Repo:  $RIG_DIR   (rig is linked into ~/.local/bin)"
  echo ""
  echo "  Still to do by hand:"
  echo "    - Open a new terminal (or log out and in) to pick up the zsh config."
  echo "    - Approve rig's background items: System Settings → General →"
  echo "      Login Items & Extensions."
  echo "    - Sign in to 1Password, Raycast, Chrome, Zen, and Claude Code (claude → /login)."
  if [[ -n "${BREW_INSTALLED_NOW:-}" ]]; then
    echo "  Ignore Homebrew's \"Next steps\" above — your zsh config already has them."
  fi
}

main() {
  printf '%srig bootstrap%s\n' "$BOLD" "$RESET"
  preflight
  install_clt
  install_homebrew
  clone_rig
  hand_off
}

if [[ -z "${BASH_SOURCE[0]:-}" || "${BASH_SOURCE[0]}" == "$0" ]]; then main "$@"; fi

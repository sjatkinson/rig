#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/utils.sh
source "$SCRIPT_DIR/../lib/utils.sh"

if ! is_mac; then
  print_warn "brew-maintenance.sh is macOS only — skipping."
  exit 0
fi

require brew

LOG_DIR="$HOME/.local/log/brew"
mkdir -p "$LOG_DIR"

AGENTS_DIR="$HOME/Library/LaunchAgents"
PLIST_UPDATE="$AGENTS_DIR/com.bootstrap.brew-update.plist"
PLIST_CHECK="$AGENTS_DIR/com.bootstrap.brew-check.plist"

notify() {
  local title="$1"
  local message="$2"
  osascript -e "display notification \"$message\" with title \"$title\" sound name \"Glass\""
}

cmd_update() {
  local log="$LOG_DIR/update.log"
  {
    echo "=== $(date) ==="
    brew update
  } >> "$log" 2>&1
}

cmd_check() {
  local log="$LOG_DIR/check.log"
  {
    echo "=== $(date) ==="

    # --- Outdated packages ---
    outdated="$(brew outdated)"
    if [[ -n "$outdated" ]]; then
      count="$(echo "$outdated" | wc -l | tr -d ' ')"
      notify "Homebrew" "$count package(s) outdated — run brew upgrade"
      echo "Outdated:"
      echo "$outdated"
    else
      echo "All packages up to date."
    fi

    # --- Outdated casks ---
    outdated_casks="$(brew outdated --cask)"
    if [[ -n "$outdated_casks" ]]; then
      count="$(echo "$outdated_casks" | wc -l | tr -d ' ')"
      notify "Homebrew Casks" "$count cask(s) outdated — run brew upgrade --cask"
      echo "Outdated casks:"
      echo "$outdated_casks"
    fi

    # --- Doctor ---
    doctor_out="$(brew doctor 2>&1 || true)"
    if ! echo "$doctor_out" | grep -q "Your system is ready to brew"; then
      notify "Homebrew Doctor" "Issues found — check ~/.local/log/brew/check.log"
      echo "Doctor output:"
      echo "$doctor_out"
    fi

  } >> "$log" 2>&1
}

write_plist() {
  local plist="$1"
  local label="$2"
  local subcmd="$3"
  local hour="$4"
  local minute="$5"
  local weekday="${6:-}"  # empty = daily

  local script_path
  script_path="$(realpath "$0")"

  local weekday_xml=""
  if [[ -n "$weekday" ]]; then
    weekday_xml="
		<key>Weekday</key>
		<integer>${weekday}</integer>"
  fi

  cat > "$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>${label}</string>
	<key>ProgramArguments</key>
	<array>
		<string>${script_path}</string>
		<string>${subcmd}</string>
	</array>
	<key>StartCalendarInterval</key>
	<dict>
		<key>Hour</key>
		<integer>${hour}</integer>
		<key>Minute</key>
		<integer>${minute}</integer>${weekday_xml}
	</dict>
	<key>StandardOutPath</key>
	<string>${LOG_DIR}/${subcmd}.log</string>
	<key>StandardErrorPath</key>
	<string>${LOG_DIR}/${subcmd}.log</string>
	<key>EnvironmentVariables</key>
	<dict>
		<key>PATH</key>
		<string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string>
	</dict>
</dict>
</plist>
EOF
}

cmd_setup() {
  mkdir -p "$AGENTS_DIR"
  local script_path
  script_path="$(realpath "$0")"

  # Unload existing agents if present so we can replace them cleanly
  for plist in "$PLIST_UPDATE" "$PLIST_CHECK"; do
    if [[ -f "$plist" ]]; then
      launchctl unload "$plist" 2>/dev/null || true
    fi
  done

  # 2:00am daily — brew update
  write_plist "$PLIST_UPDATE" "com.bootstrap.brew-update" "update" 2 0
  launchctl load "$PLIST_UPDATE"
  print_ok "Brew update agent installed (2:00am daily)"

  # 9:00am Monday — outdated check + doctor
  write_plist "$PLIST_CHECK" "com.bootstrap.brew-check" "check" 9 0 1
  launchctl load "$PLIST_CHECK"
  print_ok "Brew check agent installed (9:00am Monday)"

  print_warn "macOS will prompt to allow background activity — approve in System Settings → General → Login Items & Extensions"
}

case "${1:-}" in
  update) cmd_update ;;
  check)  cmd_check  ;;
  setup)  cmd_setup  ;;
  *)
    print_error "Usage: brew-maintenance.sh [setup|update|check]"
    exit 1
    ;;
esac

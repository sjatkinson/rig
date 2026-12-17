#!/usr/bin/env bash
# Rex app settings: appearance and the rest of the app's preferences, from
# catalog/prefs/com.superlogical.rex.json (made with `rig capture rex`).
# init.lua (key bindings) comes from the dotfiles repo, not from here.
#
# On a machine where Rex has never been set up, also close the Onboarding
# session the Rex server creates on its first start, so the app opens straight
# to a normal session instead of the setup walkthrough.
set -euo pipefail
# shellcheck source=../lib/utils.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

print_step "Rex settings"

DOMAIN=com.superlogical.rex
PREFS="$RIG_DIR/catalog/prefs/$DOMAIN.json"
PY=/usr/bin/python3

if [[ ! -d /Applications/Rex.app ]]; then
  print_warn "Rex.app is not installed — skipped"
  exit 0
fi

# Never set up: Rex writes Onboarding.firstRun once its walkthrough is done.
fresh=0
defaults read "$DOMAIN" Onboarding.firstRun >/dev/null 2>&1 || fresh=1

if differ="$("$PY" "$RIG_DIR/lib/prefs.py" diff "$DOMAIN" "$PREFS")"; then
  print_ok "Settings match the catalog"
else
  status=$?
  [[ "$status" == 1 ]] || exit "$status"
  if pgrep -x Rex >/dev/null; then
    # A running app keeps its own copy of its settings and may write it back.
    print_warn "Settings differ from the catalog, but Rex is running — not changed:"
    printf '%s\n' "$differ" | sed 's/^/      /'
    print_warn "Quit Rex, then run: rig apply --only rex"
    exit 1
  else
    "$PY" "$RIG_DIR/lib/prefs.py" apply "$DOMAIN" "$PREFS" | sed 's/^/      set /'
    print_ok "Settings applied"
  fi
fi

if [[ "$fresh" == 1 ]] && command -v rex >/dev/null 2>&1; then
  # `rex` starts the local server if it isn't running; that first start is
  # what creates the Onboarding session.
  ids="$(rex session ls --json 2>/dev/null | "$PY" -c '
import json, sys
for s in json.load(sys.stdin).get("sessions", []):
    if s.get("label") == "Onboarding":
        print(s["session_id"])
')" || ids=""
  if [[ -n "$ids" ]]; then
    # shellcheck disable=SC2086  # one session ID per word
    rex kill $ids >/dev/null
    print_ok "Closed the Onboarding session"
  fi
fi

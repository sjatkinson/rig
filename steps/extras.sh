#!/usr/bin/env bash
# Things no catalog covers.
set -euo pipefail
# shellcheck source=../lib/utils.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.sh"

load_brew_env
require mise

print_step "Extras"

# Playwright chromium — used by playwright-go in Go project tests. Pre-installing
# avoids the download on the first `go test`. Idempotent: skips if cached.
mise exec node@lts -- npx -y playwright install chromium
print_ok "Playwright chromium"

# TODO (linux): npx playwright install-deps chromium

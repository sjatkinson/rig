#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/utils.sh
source "$SCRIPT_DIR/../lib/utils.sh"

print_step "SSH key setup"

KEY="$HOME/.ssh/id_ed25519"

if [[ -f "$KEY" ]]; then
  print_ok "SSH key already exists — skipping generation"
else
  ssh-keygen -t ed25519 -C "$IDENTITY_EMAIL" -f "$KEY" -N ""
  print_ok "SSH key generated: $KEY"
fi

# Ensure ssh-agent is running and key is loaded
eval "$(ssh-agent -s)" > /dev/null
if is_mac; then
  ssh-add --apple-use-keychain "$KEY" 2>/dev/null
else
  ssh-add "$KEY" 2>/dev/null
fi

# Check if GitHub already trusts this key — if so, nothing left to do
ssh_output="$(ssh -T git@github.com 2>&1 || true)"
if echo "$ssh_output" | grep -q "successfully authenticated"; then
  print_ok "GitHub SSH authentication already verified"
else
  echo ""
  echo "Your public key:"
  echo ""
  cat "${KEY}.pub"
  echo ""

  if is_mac; then
    cat "${KEY}.pub" | pbcopy
    print_ok "Public key copied to clipboard"
    open "https://github.com/settings/ssh/new"
  elif command -v xclip &>/dev/null; then
    cat "${KEY}.pub" | xclip -selection clipboard
    print_ok "Public key copied to clipboard"
  else
    print_warn "Copy the public key above manually"
  fi

  print_warn "Add the key to GitHub → Settings → SSH keys"
  print_warn "Also add to any self-hosted git instances"
  echo ""

  read -rp "Press enter once you've added the key to continue..."

  ssh_output="$(ssh -T git@github.com 2>&1 || true)"
  if echo "$ssh_output" | grep -q "successfully authenticated"; then
    print_ok "GitHub SSH authentication verified"
  else
    print_warn "Could not verify GitHub SSH — check your key was added correctly"
    echo "  $ssh_output"
  fi
fi

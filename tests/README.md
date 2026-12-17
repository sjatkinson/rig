# Laptop readiness tests

Local regression checks (no installers or network; isolated home directories):

```sh
PYTHONDONTWRITEBYTECODE=1 /usr/bin/python3 -m unittest discover -s tests -v
```

Run acceptance checks only in a disposable Tart VM. Use a new clone of
`tahoe-vanilla`, not a VM that already has developer tools installed. Do not
open Rex or Neovim before bootstrap finishes.

A candidate branch can be tested without changing main. In the guest:

```sh
curl -fsSL https://raw.githubusercontent.com/sjatkinson/rig/codex/laptop-readiness/bootstrap.sh -o /tmp/rig-bootstrap.sh
RIG_BRANCH=codex/laptop-readiness RIG_SKIP_SSH=1 bash /tmp/rig-bootstrap.sh
zsh -lic 'bash ~/devel/rig/tests/verify-vm.sh'
zsh -lic 'nvim "+luafile $HOME/devel/rig/tests/verify-nvim.lua"'
```

Run the Neovim check in a terminal (or SSH with `-tt`); mason-lspconfig
intentionally skips automatic LSP installs in headless mode.
The Neovim check uses the real user configuration and waits up to ten minutes
for its first-start installs; it does not install tools independently to conceal
missing startup dependencies. It checks Mason receipts and loads every configured
parser. It is not a substitute for editing files in the UI.

Repeat bootstrap, then `rig apply`, and repeat the checks. If a download fails,
rerun bootstrap: installed components should be reused and the incomplete step
retried. A failure must return nonzero and must not print a completion banner.

Before using the laptop, manually check Ghostty and Rex fonts, themes, shortcuts,
and terminal behavior, plus Neovim editing/completion. Test GitHub key registration
separately; `RIG_SKIP_SSH=1` intentionally avoids registering throwaway VM keys.

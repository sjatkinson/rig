# bootstrap

My personal machine setup scripts for macOS (and eventually Linux). Not intended for general use — identity, dotfiles repos, and tool choices are hardcoded for my setup.

## Usage

```bash
bootstrap.sh
```

All scripts are idempotent — safe to re-run on an existing machine.

## What it does

Steps run in this order:

| Step | Script | What it does |
|------|--------|--------------|
| 1 | `scripts/ssh.sh` | Generates ed25519 key, copies to clipboard, opens GitHub, verifies auth |
| 2 | `scripts/dotfiles.sh` | Clones dotfiles repos, stows configs, installs `~/.zshenv` (sets `ZDOTDIR`) |
| 3 | `core/brew.sh` | Installs Homebrew, adds shellenv to `.zprofile` |
| 4 | `core/mise.sh` | Installs mise |
| 5 | `scripts/git.sh` | Sets global git config, aliases, and `~/.gitignore_global` |
| 6 | `scripts/brew.sh` | Installs CLI tools, casks, and fonts via Homebrew |
| 7 | `scripts/brew-maintenance.sh` | Registers launchd agents for nightly updates and weekly outdated checks |
| 8 | `scripts/mise.sh` | Installs go, zig, and node via mise; adds activation hook to `.zshrc` |

> **Note:** dotfiles must run before the package managers because they install
> `~/.zshenv`, which sets `ZDOTDIR`. Scripts that write to the zsh config tree
> depend on this.

## Prerequisites

- macOS (Linux support is planned but incomplete)
- Internet access
- A GitHub account to receive the SSH key

## Identity

Name and email are defined once in `lib/utils.sh` (`IDENTITY_NAME`, `IDENTITY_EMAIL`)
and used by both `scripts/ssh.sh` and `scripts/git.sh`.

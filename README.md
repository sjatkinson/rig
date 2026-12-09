# bootstrap

My personal machine setup scripts for macOS (and eventually Linux). Not intended for general use — identity, dotfiles repos, and tool choices are hardcoded for my setup.

## Usage

New machine (work in progress):

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/sjatkinson/rig/main/bootstrap.sh)"
```

`bootstrap.sh` installs the Xcode Command Line Tools and Homebrew, clones this
repo to `~/devel/projects/rig`, runs `rig apply`, then sets up the SSH key,
switches repo remotes to SSH, and registers the launchd agents.

After that, on any machine:

```bash
rig apply                # make this machine match the catalog
rig apply --only mise    # one step
```

All steps are idempotent — safe to re-run.

## The catalog

| File | What it holds |
|------|---------------|
| `catalog/Brewfile` | CLI tools, apps, fonts (`brew bundle`) |
| `catalog/mise.toml` | Language runtimes; symlinked to `~/.config/mise/config.toml` |
| `catalog/dotfiles.conf` | Git repos cloned into `$HOME`, with stow/make setup |

## `rig apply` steps

| Step | What it does |
|------|--------------|
| `steps/brew.sh` | `brew bundle` the Brewfile (never upgrades or removes) |
| `steps/dotfiles.sh` | Clone or fast-forward each repo, then stow / make |
| `steps/shell.sh` | Verify `~/.zshenv`, brew shellenv and mise activate (they live in zshdot) |
| `steps/mise.sh` | Link the catalog as mise's global config, `mise install` |
| `steps/git-config.sh` | Global git config, aliases, `~/.gitignore_global` |
| `steps/claude.sh` | Claude Code via the native installer (it updates itself) |

Bootstrap-only, in `once/`: `ssh.sh` (key + GitHub), `remotes.sh` (HTTPS → SSH),
`brew-maintenance.sh setup` (launchd: nightly `brew update`, weekly check).

## Prerequisites

- macOS (Linux support is planned but incomplete)
- Internet access
- A GitHub account to receive the SSH key

## Identity

Name and email are defined once in `lib/utils.sh` (`IDENTITY_NAME`, `IDENTITY_EMAIL`)
and used by both `once/ssh.sh` and `steps/git-config.sh`.

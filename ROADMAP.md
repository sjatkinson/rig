# Roadmap

## Near term

- **Clean machine verification** — test full `bootstrap.sh` run on a fresh macOS VM (Tart) with no pre-existing `~/.config/zsh` to confirm the dotfiles-first ordering holds end-to-end.

- **`scripts/projects.sh`** — clone work repos on a new machine and run `mise trust` in each. Blocked until the set of repos stabilises.

## Future / nice to have

- **Linux support** — most scripts are macOS-only. Gaps to fill:
  - `core/brew.sh` has no Linux equivalent (use system package manager or `nix`?)
  - `scripts/mise.sh`: add `clang` via mise on Linux (Xcode CLT covers macOS)
  - `scripts/brew-maintenance.sh`: needs a Linux scheduler equivalent (systemd timers)

- **Dotfiles repo cleanup** — rename default branch from `master` → `main` on GitHub for the dotfiles repo, then delete the remote `master` branch.

- **Brewfile** — migrate `scripts/brew.sh` from a manual loop to `brew bundle` with a `Brewfile`. Easier to diff and review package changes.

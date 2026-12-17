# rig

rig sets up my macOS development machines and keeps their tools and configuration
in sync. It installs packages, language runtimes, dotfiles, Git settings, and Rex
preferences from a catalog in this repository.

I use it for a few personal machines and disposable VMs. Chef, Puppet, and Ansible
are more machinery than I need for that. Shell scripts, Git, Homebrew, and mise
cover the work, and I can read or run each setup step on its own.

This is my personal setup: the catalog, dotfiles repositories, and Git identity
are specific to me. macOS is supported; Linux support is planned.

## Set up a new machine

Start with a macOS administrator account, internet access, and access to your
GitHub account. Run this as your normal user, not as root:

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/sjatkinson/rig/main/bootstrap.sh)"
```

Bootstrap:

1. Installs the Xcode Command Line Tools and Homebrew, asking for sudo if needed.
2. Clones this repository into `~/devel/rig` and runs `rig apply`.
3. Creates or reuses `~/.ssh/id_ed25519` and asks you to register it with GitHub.
4. Switches eligible repository remotes to SSH once authentication works.
5. Registers the Homebrew maintenance jobs described below.

After it finishes:

- Open a new terminal to load the shell configuration and put `rig` on your PATH.
- Approve background activity in System Settings → General → Login Items & Extensions.
- Sign in to 1Password, Raycast, browsers, and Claude Code as needed.
- Open Ghostty, Rex, and Neovim to check fonts, shortcuts, and editing behavior.

If setup fails, resolve the reported error and run the same command again.
Completed installations are reused. Bootstrap can also be rerun from the clone:

```sh
bash ~/devel/rig/bootstrap.sh
```

## Apply changes to an existing machine

```sh
rig apply                 # pull this repo, then run all setup steps
rig steps                 # list step names in execution order
rig apply --only mise     # pull this repo, then run just the mise step
rig apply --no-pull        # apply the local checkout without pulling it
rig help
```

`rig apply` first fast-forwards this repository from its upstream. It stops if
tracked files have uncommitted changes or the pull fails. Commit or set aside
those changes before retrying. Use `--no-pull` when deliberately testing local
edits; dotfiles repositories still update during the dotfiles step.

Steps can be rerun. Apply installs missing packages and updates configuration;
it does not uninstall tools removed from the catalog. Homebrew packages are
installed without upgrading existing ones. Versions such as `latest` and `lts`
in the mise catalog can resolve differently over time, so the catalog does not
currently guarantee identical versions on every machine.

| Step | What it does |
| --- | --- |
| `brew` | Installs CLI tools, apps, and fonts from the Brewfile |
| `dotfiles` | Clones or fast-forwards dotfiles repos, then runs their stow or make setup |
| `shell` | Checks the zsh configuration, Homebrew PATH setup, and mise activation |
| `mise` | Links the global mise config to the catalog and installs its runtimes and tools |
| `git-config` | Sets global Git identity, aliases, defaults, and a global ignore file |
| `claude` | Installs Claude Code using its native installer |
| `rex` | Applies the saved Rex preferences |
| `projects` | Clones missing project repositories; leaves existing working copies unchanged |

Git identity is defined in `lib/utils.sh`. Shell configuration lives in the
zshdot repository, not in rig's shell step. Claude Code manages its own updates.

## Change the setup

The catalog uses the tools' own configuration formats:

| File | Contents |
| --- | --- |
| `catalog/Brewfile` | Homebrew CLI tools, apps, and fonts |
| `catalog/mise.toml` | Language runtimes and their tools |
| `catalog/dotfiles.conf` | Repository URL, destination, and setup command for each dotfiles repo |
| `catalog/projects.conf` | Project repository URLs and clone destinations |
| `catalog/prefs/<domain>.json` | Saved app preferences; currently Rex |

To add a package or change a runtime version, edit the corresponding catalog
file, apply it locally, review the diff, then commit and push:

```sh
cd ~/devel/rig
# Edit catalog/Brewfile or catalog/mise.toml.
rig apply --no-pull
git diff
```

Run `rig apply` on the other machines after pushing. Removing a catalog entry
stops rig from installing it on new machines; uninstall existing copies
separately.

`~/.config/mise/config.toml` is a symlink to `catalog/mise.toml`, so `mise use -g`
also edits the catalog. Review those changes before committing.

Dotfiles live in separate Git repositories. Commit and push changes in the
relevant repository; the next `rig apply` pulls them. Each line in
`catalog/dotfiles.conf` has this form:

```text
url | destination | setup
```

Setup is `stow:package1,package2`, `make`, or `none`. Existing repositories must
have no tracked-file changes and be able to fast-forward. Resolve any stow
conflicts reported by apply, then rerun it.

Project repositories are listed in `catalog/projects.conf`, one `url | destination`
per line. The directory convention is `~/devel/<repo>` for my projects and
`~/devel/oss/<repo>` for upstream clones and forks. Bootstrap and `rig apply`
clone missing repositories. Existing working copies are left alone: rig does not
pull, switch branches, reset changes, build projects, or trust their mise configs.
Pull updates yourself when you are ready. To clone only missing projects:

```sh
rig apply --only projects
```

### Save Rex preferences

Change preferences in Rex, then capture them:

```sh
rig capture rex
git diff -- catalog/prefs/
```

Review, commit, and push the result. Capture excludes keys matching the `skip`
patterns in the preferences file. Add patterns there for machine-specific state
such as window positions or caches that should not be shared.

On another machine, quit Rex and run:

```sh
rig apply --only rex
```

Apply writes only the keys in the catalog. If preferences differ while Rex is
running, it leaves them unchanged and reports a failure; quit Rex and retry.

## Updates and maintenance

Bootstrap installs two per-user launchd jobs:

- Daily at 2:00 a.m.: `brew update` refreshes package metadata.
- Mondays at 9:00 a.m.: checks outdated packages and `brew doctor`, and sends notifications.

Logs are in `~/.local/log/brew/`. These jobs do not upgrade installed packages.
Review and run upgrades yourself with Homebrew or mise. There is currently no
`rig upgrade`, `rig check`, or automatic removal command.

## Test changes in a VM

Use a fresh Tart VM for bootstrap changes. The following assumes a local
`tahoe-vanilla` image with no Command Line Tools or Homebrew, and an unused VM
name:

```sh
# On the host:
tart clone tahoe-vanilla rig-test-new
tart run rig-test-new &
ssh admin@$(tart ip rig-test-new)    # image password: admin
```

Inside the VM, run the normal bootstrap with SSH registration skipped:

```sh
RIG_SKIP_SSH=1 bash -c "$(curl -fsSL https://raw.githubusercontent.com/sjatkinson/rig/main/bootstrap.sh)"
```

This also keeps remotes on HTTPS. To test a branch, push it first and use its
name in both the download URL and `RIG_BRANCH`:

```sh
curl -fsSL https://raw.githubusercontent.com/sjatkinson/rig/BRANCH/bootstrap.sh -o /tmp/rig-bootstrap.sh
RIG_BRANCH=BRANCH RIG_SKIP_SSH=1 bash /tmp/rig-bootstrap.sh
```

Use the same `RIG_BRANCH` when rerunning bootstrap in that clone. GitHub-based
tests use pushed commits; local uncommitted edits are not included.

Wait for bootstrap to finish before opening Rex or Neovim. Run the acceptance
checks in `tests/README.md`, repeat bootstrap and apply, then check the UI apps.
Test GitHub key registration separately without `RIG_SKIP_SSH`, and remove the
throwaway VM key from GitHub afterward.

Local regression tests do not run installers or require network access:

```sh
PYTHONDONTWRITEBYTECODE=1 /usr/bin/python3 -m unittest discover -s tests -v
```

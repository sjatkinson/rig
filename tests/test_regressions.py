"""Host-safe regression tests: isolated HOME, stub installers, no network."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]


class RegressionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="rig-tests-")
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.home = self.base / "home"
        self.home.mkdir()
        self.bin = self.base / "bin"
        self.bin.mkdir()
        self.repo = self.base / "rig"
        self.repo.mkdir()
        for name in ("steps", "lib", "once", "catalog", "bin"):
            shutil.copytree(ROOT / name, self.repo / name)
        # No host Homebrew environment; tools are all controlled by this test.
        with (self.repo / "lib/utils.sh").open("a") as f:
            f.write('\nload_brew_env() { :; }\n')
        self.env = dict(os.environ, HOME=str(self.home), RIG_DIR=str(self.repo),
                        XDG_CONFIG_HOME=str(self.home / ".config"),
                        PATH=str(self.bin) + ":/usr/bin:/bin:/usr/sbin:/sbin")

    def stub(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/bash\n" + body + "\n")
        path.chmod(0o755)

    def run_bash(self, script, cwd=None):
        return subprocess.run(["/bin/bash", "-c", script], env=self.env,
                              cwd=cwd, text=True, capture_output=True)

    def test_clt_fallback_for_missing_label_and_failed_install(self):
        for listing in ("echo 'No updates'", "echo '* Label: Command Line Tools 99'"):
            with self.subTest(listing=listing):
                self.stub("softwareupdate", 'if [[ "$1" == -l ]]; then ' + listing + '; else exit 1; fi')
                self.stub("sudo", 'if [[ "$1" == softwareupdate ]]; then shift; exec "$@"; fi\nexit 0')
                self.stub("xcode-select", 'touch "$HOME/clt-done"')
                marker = self.home / "clt-done"
                if marker.exists():
                    marker.unlink()
                result = self.run_bash('source "' + str(ROOT / "bootstrap.sh") + '"\n'
                    'clt_installed() { [[ -f "$HOME/clt-done" ]]; }\ninstall_clt')
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertTrue(marker.exists())
                self.assertIn("opening Apple's installer", result.stdout)

    def test_github_success_with_exit_one_converts_remotes(self):
        self.stub("ssh", 'echo "Hi! You have successfully authenticated, but GitHub does not provide shell access."; exit 1')
        self.stub("git", 'if [[ "$*" == *get-url* ]]; then echo https://github.com/sjatkinson/rig.git; else echo "$*" >> "$HOME/git-calls"; fi')
        (self.repo / ".git").mkdir()
        result = self.run_bash('bash "$RIG_DIR/once/remotes.sh"')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("remote set-url origin git@github.com:sjatkinson/rig.git", (self.home / "git-calls").read_text())

    def test_failed_clone_is_not_reported_as_success(self):
        self.stub("git", "exit 1")
        (self.repo / "catalog/dotfiles.conf").write_text('https://example.invalid/repo | ~/repo | none\n')
        result = self.run_bash('bash "$RIG_DIR/steps/dotfiles.sh"')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("✓ repo cloned", result.stdout)
        self.assertIn("Dotfiles incomplete", result.stderr)

    def test_stow_conflict_returns_failure(self):
        dest = self.home / "repo"
        (dest / ".git").mkdir(parents=True)
        (dest / "config").mkdir()
        self.stub("git", "exit 0")
        self.stub("stow", "exit 1")
        (self.repo / "catalog/dotfiles.conf").write_text('https://example.invalid/repo | ~/repo | stow:config\n')
        result = self.run_bash('bash "$RIG_DIR/steps/dotfiles.sh"')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Dotfiles incomplete", result.stderr)

    def test_dirty_dotfiles_do_not_run_setup(self):
        dest = self.home / "repo"
        (dest / ".git").mkdir(parents=True)
        self.stub("git", '[[ "$*" != *status* ]] || echo " M config"')
        self.stub("make", 'touch "$HOME/setup-ran"')
        (self.repo / "catalog/dotfiles.conf").write_text('https://example.invalid/repo | ~/repo | make\n')
        result = self.run_bash('bash "$RIG_DIR/steps/dotfiles.sh"')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.home / "setup-ran").exists())

    def test_mise_is_independent_of_project_and_shell_overrides(self):
        self.stub("mise", '[[ "$PWD" == / && "$MISE_GLOBAL_CONFIG_FILE" == "$RIG_DIR/catalog/mise.toml" && "$MISE_SYSTEM_CONFIG_FILE" == "$MISE_GLOBAL_CONFIG_FILE" && -z "${MISE_PYTHON_VERSION:-}" && -z "${MISE_ENV:-}" ]] || exit 9')
        self.env.update(MISE_PYTHON_VERSION="2.7", MISE_ENV="other")
        project = self.home / "project"
        project.mkdir()
        (project / "mise.toml").write_text('[tools]\npython = "2.7"\n')
        result = self.run_bash('bash "$RIG_DIR/steps/mise.sh"', cwd=project)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / ".config/mise/config.toml").resolve(), (self.repo / "catalog/mise.toml").resolve())

    def test_projects_clone_and_preserve_existing_work(self):
        source = self.base / "source"
        def git(*args):
            return subprocess.run(["/usr/bin/git", *map(str, args)], env=self.env,
                                  check=True, text=True, capture_output=True)
        git("init", source)
        (source / "file").write_text("original\n")
        git("-C", source, "add", "file")
        git("-C", source, "-c", "user.name=Test", "-c", "user.email=test@example.com",
            "commit", "-m", "Initial")
        (self.repo / "catalog/projects.conf").write_text(
            f"# Projects\n\n{source} | ~/devel/my project\n")
        command = 'bash "$RIG_DIR/bin/rig" apply --no-pull --only projects'
        first = self.run_bash(command)
        self.assertEqual(first.returncode, 0, first.stdout + first.stderr)
        dest = self.home / "devel/my project"
        self.assertEqual((dest / "file").read_text(), "original\n")
        git("-C", dest, "checkout", "-b", "local-work")
        (dest / "file").write_text("my edits\n")
        (dest / "untracked").write_text("keep me\n")
        second = self.run_bash(command)
        self.assertEqual(second.returncode, 0, second.stdout + second.stderr)
        self.assertEqual((dest / "file").read_text(), "my edits\n")
        self.assertTrue((dest / "untracked").exists())
        self.assertEqual(git("-C", dest, "branch", "--show-current").stdout.strip(), "local-work")

    def test_project_conflicts_and_clone_failures_fail_apply(self):
        dest = self.home / "occupied"
        dest.mkdir()
        (dest / "keep").write_text("keep me")
        self.stub("git", "exit 1")
        (self.repo / "catalog/projects.conf").write_text(
            "https://example.invalid/one | ~/occupied\n"
            "https://example.invalid/two | ~/missing\n")
        result = self.run_bash('bash "$RIG_DIR/bin/rig" apply --no-pull --only projects')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("exists but is not a Git working copy", result.stderr)
        self.assertIn("Could not clone", result.stderr)
        self.assertNotIn("rig apply complete.", result.stdout)
        self.assertEqual((dest / "keep").read_text(), "keep me")

    def test_apply_failure_does_not_print_complete(self):
        (self.repo / "steps/mise.sh").write_text('#!/bin/bash\nexit 7\n')
        result = self.run_bash('bash "$RIG_DIR/bin/rig" apply --no-pull --only mise')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("rig apply complete.", result.stdout)
        self.assertIn("mise failed", result.stderr)

    def test_unknown_step_rejected_even_if_file_exists(self):
        result = self.run_bash('bash "$RIG_DIR/bin/rig" apply --no-pull --only ../once/ssh')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("No such step", result.stderr)

    def test_preferences_first_run_and_idempotence(self):
        spec = importlib.util.spec_from_file_location("prefs", ROOT / "lib/prefs.py")
        prefs = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(prefs)
        config = self.base / "prefs.json"
        config.write_text(json.dumps({"values": {"theme": "dark"}}))
        with patch.object(prefs, "read_domain", return_value={}), patch.object(prefs.subprocess, "run") as run:
            prefs.apply("test.domain", config)
            self.assertEqual(run.call_count, 1)
            self.assertEqual(run.call_args.args[0][:3], ["defaults", "import", "test.domain"])
        with patch.object(prefs, "read_domain", return_value={"theme": "dark"}), patch.object(prefs.subprocess, "run") as run:
            prefs.apply("test.domain", config)
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()

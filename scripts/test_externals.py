"""Tests for externals.py, on throwaway directories only."""

import contextlib
import io
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import externals

COMMIT = "c6bfe453920f579a497019f3b03e8adbf182c32d"
DIGEST = "sha256:556c969cc9fbf10e7a3197d1ce0591f9f627af3d2eb3a426b8f10b06e48b7ff3"
LOCK = {
    "version": 2,
    "skills": {
        "from-git": {"commit": COMMIT, "source": "acme/skills", "sourceType": "github"},
        "from-site": {
            "source": "example.test",
            "sourceType": "well-known",
            "sourceUrl": "https://example.test",
            "wellKnownDigest": DIGEST,
        },
    },
}


def cells(line: str) -> list[str]:
    """The cells of a line of a `versions` table: a cell may hold single spaces."""
    return re.split(r" {2,}", line.strip())


def write_skill(directory: Path, frontmatter: str = "name: x", **manifests: dict) -> Path:
    directory.mkdir(parents=True)
    (directory / "SKILL.md").write_text(f"---\n{frontmatter}\n---\n\n# Skill\n")
    for filename, content in manifests.items():
        (directory / filename.replace("_json", ".json")).write_text(json.dumps(content))
    return directory


class ExternalsTestCase(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve() / "repo"
        self.home = Path(temporary.name).resolve() / "home"
        skills = self.root / externals.SKILLS_DIR
        write_skill(skills / "from-git")
        write_skill(skills / "from-site", package_json={"version": "3.4.0"})
        (self.root / externals.SKILLS_LOCK).write_text(json.dumps(LOCK))

    def run_main(self, command: str) -> int:
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            return externals.main([command], root=self.root)


class ReadVersionTest(ExternalsTestCase):
    def test_release_manifest_wins_over_package_manifest(self):
        skill = write_skill(
            self.root / "a",
            **{"skill-release_json": {"version": "2.0.0"}, "package_json": {"version": "1.0.0"}},
        )
        self.assertEqual(externals.read_version(skill), "2.0.0")

    def test_package_manifest(self):
        skill = write_skill(self.root / "b", package_json={"version": "1.2.3"})
        self.assertEqual(externals.read_version(skill), "1.2.3")

    def test_skill_metadata(self):
        skill = write_skill(
            self.root / "c", 'name: c\nlicense: MIT\nmetadata:\n  author: someone\n  version: "3.4"'
        )
        self.assertEqual(externals.read_version(skill), "3.4")

    def test_a_version_outside_metadata_is_not_a_declaration(self):
        skill = write_skill(self.root / "d", "name: d\nversion: 9.9.9")
        self.assertEqual(externals.read_version(skill), externals.UNDECLARED)

    def test_no_declaration_is_never_invented(self):
        self.assertEqual(externals.read_version(write_skill(self.root / "e")), externals.UNDECLARED)


class ReportTest(ExternalsTestCase):
    def test_a_git_source_is_pinned_at_its_commit(self):
        row = next(line for line in externals.render(externals.collect(self.root)).splitlines() if "from-git" in line)
        self.assertIn(f"| {externals.UNDECLARED} |", row)
        self.assertIn("[acme/skills](https://github.com/acme/skills)", row)
        self.assertIn(f"[`{COMMIT[:7]}`](https://github.com/acme/skills/commit/{COMMIT})", row)

    def test_a_site_source_is_pinned_at_its_digest(self):
        row = next(line for line in externals.render(externals.collect(self.root)).splitlines() if "from-site" in line)
        self.assertIn("| 3.4.0 |", row)
        self.assertIn("[example.test](https://example.test)", row)
        self.assertIn(f"`{DIGEST[:19]}`", row)

    def test_generate_then_check_agree(self):
        self.assertEqual(self.run_main("generate"), 0)
        self.assertEqual(self.run_main("check"), 0)

    def test_check_fails_without_a_report(self):
        self.assertEqual(self.run_main("check"), 1)

    def test_check_fails_on_a_hand_edited_report(self):
        self.run_main("generate")
        report = self.root / externals.REPORT
        report.write_text(report.read_text().replace("3.4.0", "3.5.0"))
        self.assertIn(f"{externals.REPORT} is out of date", " ".join(externals.drift(self.root)))

    def test_check_fails_on_a_new_version_not_reported(self):
        self.run_main("generate")
        package = self.root / externals.SKILLS_DIR / "from-site/package.json"
        package.write_text(json.dumps({"version": "3.5.0"}))
        self.assertEqual(self.run_main("check"), 1)

    def test_check_fails_on_an_unlocked_copy(self):
        self.run_main("generate")
        write_skill(self.root / externals.SKILLS_DIR / "stray")
        self.assertIn("stray: present", " ".join(externals.drift(self.root)))

    def test_check_fails_on_a_missing_copy(self):
        self.run_main("generate")
        skill = self.root / externals.SKILLS_DIR / "from-git"
        (skill / "SKILL.md").unlink()
        self.assertIn("from-git: declared", " ".join(externals.drift(self.root)))


class ChangesTest(ExternalsTestCase):
    def snapshot(self) -> list[dict]:
        return [externals.asdict(item) for item in externals.collect(self.root)]

    def test_a_new_version_is_announced(self):
        before = self.snapshot()
        package = self.root / externals.SKILLS_DIR / "from-site/package.json"
        package.write_text(json.dumps({"version": "3.5.0"}))
        body = externals.describe_changes(before, externals.collect(self.root))
        self.assertIn("- `from-site` 3.4.0 → 3.5.0", body)
        self.assertNotIn("from-git", body)

    def test_an_asset_without_a_version_is_announced_by_its_commit(self):
        before = self.snapshot()
        lock = json.loads((self.root / externals.SKILLS_LOCK).read_text())
        lock["skills"]["from-git"]["commit"] = "1234567890abcdef1234567890abcdef12345678"
        (self.root / externals.SKILLS_LOCK).write_text(json.dumps(lock))
        body = externals.describe_changes(before, externals.collect(self.root))
        self.assertIn(f"- `from-git` {COMMIT[:7]} → 1234567", body)

    def test_a_new_revision_of_the_same_version_is_announced(self):
        before = self.snapshot()
        lock = json.loads((self.root / externals.SKILLS_LOCK).read_text())
        lock["skills"]["from-site"]["wellKnownDigest"] = "sha256:" + "0" * 64
        (self.root / externals.SKILLS_LOCK).write_text(json.dumps(lock))
        body = externals.describe_changes(before, externals.collect(self.root))
        self.assertIn("- `from-site` 3.4.0, new revision `sha256:000000000000`", body)

    def test_additions_and_removals_are_announced(self):
        before = [item for item in self.snapshot() if item["name"] != "from-site"]
        before.append({**before[0], "name": "gone"})
        body = externals.describe_changes(before, externals.collect(self.root))
        self.assertIn("- `from-site` added at 3.4.0", body)
        self.assertIn("- `gone` removed", body)

    def test_no_change_says_so(self):
        body = externals.describe_changes(self.snapshot(), externals.collect(self.root))
        self.assertIn("No version changed", body)

    def test_the_command_reads_a_list_snapshot(self):
        snapshot = self.root / "before.json"
        snapshot.write_text(json.dumps(self.snapshot()))
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            self.assertEqual(externals.main(["changes", str(snapshot)], root=self.root), 0)
        self.assertIn("No version changed", output.getvalue())


class VersionsTest(ExternalsTestCase):
    def state(self, name: str, version: str) -> str:
        return externals.installed_state(
            self.root / externals.SKILLS_DIR / name, self.home / name, version
        )

    def test_missing(self):
        self.assertEqual(self.state("from-site", "3.4.0"), "MISSING")

    def test_a_link_to_the_repository_copy_is_ok(self):
        self.home.mkdir()
        (self.home / "from-site").symlink_to(self.root / externals.SKILLS_DIR / "from-site")
        self.assertEqual(self.state("from-site", "3.4.0"), "ok")

    def test_a_foreign_copy_at_the_same_version(self):
        write_skill(self.home / "from-site", package_json={"version": "3.4.0"})
        self.assertEqual(self.state("from-site", "3.4.0"), "OUTSIDE NEO (3.4.0)")

    def test_a_foreign_copy_at_another_version(self):
        write_skill(self.home / "from-site", package_json={"version": "3.3.0"})
        self.assertEqual(self.state("from-site", "3.4.0"), "OUTSIDE NEO, DIFFERS (3.3.0)")

    def test_a_foreign_copy_without_a_version_cannot_be_called_equal(self):
        write_skill(self.home / "from-git")
        self.assertEqual(
            self.state("from-git", externals.UNDECLARED),
            f"OUTSIDE NEO, DIFFERS ({externals.UNDECLARED})",
        )

    def test_the_table_reads_the_agent_directories_from_the_environment(self):
        claude, agents = self.home / "claude", self.home / "agents"
        claude.mkdir(parents=True)
        (claude / "from-git").symlink_to(self.root / externals.SKILLS_DIR / "from-git")
        lines = self.skill_lines(claude, agents, "claude codex cursor")
        self.assertEqual(lines[0].split()[:2], ["SKILL", "REPOSITORY"])
        self.assertEqual(lines[1].split(), ["from-git", COMMIT[:7], "ok", "MISSING"])
        self.assertEqual(lines[2].split(), ["from-site", "3.4.0", "MISSING", "MISSING"])

    def skill_lines(self, claude: Path, agents: Path, present: str) -> list[str]:
        environment = {
            "CLAUDE_SKILLS_DIR": str(claude),
            "AGENTS_SKILLS_DIR": str(agents),
            "NEO_AGENTS": present,
        }
        with mock.patch.dict(os.environ, environment):
            return externals.versions(self.root).splitlines()

    def test_an_absent_agent_is_shown_as_not_installed(self):
        claude, agents = self.home / "claude", self.home / "agents"
        claude.mkdir(parents=True)
        (claude / "from-git").symlink_to(self.root / externals.SKILLS_DIR / "from-git")
        lines = self.skill_lines(claude, agents, "claude")
        self.assertEqual(cells(lines[1]), ["from-git", COMMIT[:7], "ok", "not installed"])
        self.assertEqual(cells(lines[2]), ["from-site", "3.4.0", "MISSING", "not installed"])

    def test_the_shared_directory_is_read_when_one_of_its_agents_is_present(self):
        lines = self.skill_lines(self.home / "claude", self.home / "agents", "cursor")
        self.assertEqual(cells(lines[1]), ["from-git", COMMIT[:7], "not installed", "MISSING"])

    def test_a_name_that_is_not_an_agent_is_refused(self):
        with self.assertRaises(SystemExit) as refusal:
            self.skill_lines(self.home / "claude", self.home / "agents", "claude gemini")
        self.assertIn("gemini", str(refusal.exception))

    def test_the_program_of_codex_is_found_in_its_application(self):
        tools = self.home / "tools"
        tools.mkdir(parents=True)
        (tools / "bash").symlink_to(shutil.which("bash"))
        embedded = self.home / "app/Contents/Resources/codex-cli/bin/codex"
        embedded.parent.mkdir(parents=True)
        embedded.write_text("#!/bin/sh\n")
        embedded.chmod(0o755)
        environment = {"PATH": str(tools), "CODEX_APP": str(self.home / "app")}
        with mock.patch.dict(os.environ, environment):
            self.assertEqual(externals.agent_program("codex"), str(embedded))
            self.assertEqual(externals.agent_program("claude"), "claude")


class PluginsTestCase(ExternalsTestCase):
    """A throwaway upstream repository stands in for the plugin's GitHub repository."""

    def setUp(self):
        super().setUp()
        self.upstream = self.root.parent / "upstream"
        self.upstream.mkdir()
        self.git("init", "--quiet", "--initial-branch", "main")
        self.release("pkg@1.0.0", "1.0.0")
        self.config = {
            "marketplace": {"name": "market", "owner": "someone", "description": "A market."},
            "plugins": [
                {
                    "name": "demo",
                    "description": "A demo plugin.",
                    "category": "Productivity",
                    "repository": "acme/demo",
                    "url": str(self.upstream),
                    "tag": "pkg@1.0.0",
                    "commit": "",
                    "agents": ["claude", "codex", "cursor"],
                }
            ],
        }
        self.write_config()

    def git(self, *args: str) -> str:
        # A fixed identity and no signing: the machine's own git settings must not apply.
        identity = ["-c", "user.name=test", "-c", "user.email=test@test.local"]
        identity += ["-c", "commit.gpgsign=false", "-c", "tag.gpgsign=false"]
        return subprocess.run(
            ["git", "-C", str(self.upstream), *identity, *args],
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()

    def release(self, tag: str, version: str, annotated: bool = False) -> str:
        manifest = self.upstream / ".claude-plugin/plugin.json"
        manifest.parent.mkdir(exist_ok=True)
        manifest.write_text(json.dumps({"name": "demo", "version": f"9.{version}"}))
        self.git("add", "-A")
        self.git("commit", "--quiet", "-m", f"release {version}")
        self.git("tag", *(["-a", "-m", tag] if annotated else []), tag)
        return self.git("rev-parse", "HEAD")

    def write_config(self):
        path = self.root / externals.PLUGINS_CONFIG
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(externals.to_json(self.config))

    def plugin(self) -> dict:
        return externals.plugins_config(self.root)["plugins"][0]


class PluginReleaseTest(PluginsTestCase):
    def test_tag_version(self):
        self.assertEqual(externals.tag_version("@scope/pkg@0.11.2"), "0.11.2")
        self.assertEqual(externals.tag_version("v1.2.3"), "1.2.3")
        self.assertEqual(externals.tag_version("@scope/pkg@0.11.2-rc.1"), "")

    def test_the_newest_stable_release_wins(self):
        self.release("pkg@1.2.0", "1.2.0")
        newest = self.release("pkg@1.10.0", "1.10.0")
        self.assertEqual(externals.latest_release(self.plugin()), ("pkg@1.10.0", newest))

    def test_prereleases_and_other_tag_series_are_ignored(self):
        stable = self.git("rev-parse", "HEAD")
        self.release("pkg@2.0.0-rc.1", "2.0.0-rc.1")
        self.release("other@3.0.0", "3.0.0")
        self.assertEqual(externals.latest_release(self.plugin()), ("pkg@1.0.0", stable))

    def test_an_annotated_tag_resolves_to_its_commit(self):
        commit = self.release("pkg@1.1.0", "1.1.0", annotated=True)
        self.assertEqual(externals.latest_release(self.plugin()), ("pkg@1.1.0", commit))


class PluginNameTest(PluginsTestCase):
    def test_a_name_that_could_leave_the_plugins_directory_is_refused(self):
        for name in ("../elsewhere", "nested/plugin", "..", ".hidden", ""):
            self.config["plugins"][0]["name"] = name
            self.write_config()
            with self.subTest(name=name), self.assertRaises(SystemExit):
                externals.update_plugins(self.root)
        self.assertFalse((self.root / externals.PLUGINS_DIR).exists())


class PluginUpdateTest(PluginsTestCase):
    def test_the_first_update_vendors_the_pinned_release(self):
        commit = self.git("rev-parse", "HEAD")
        self.assertEqual(externals.update_plugins(self.root), ["demo nothing -> 1.0.0"])
        vendored = self.root / externals.PLUGINS_DIR / "demo"
        self.assertTrue((vendored / ".claude-plugin/plugin.json").is_file())
        self.assertFalse((vendored / ".git").exists())
        self.assertEqual(self.plugin()["commit"], commit)

    def test_an_up_to_date_plugin_is_left_alone(self):
        externals.update_plugins(self.root)
        self.assertEqual(externals.update_plugins(self.root), [])

    def test_a_new_release_replaces_the_copy_and_moves_the_pin(self):
        externals.update_plugins(self.root)
        stale = self.root / externals.PLUGINS_DIR / "demo/stale.txt"
        stale.write_text("left over from the previous release")
        commit = self.release("pkg@1.1.0", "1.1.0")
        self.assertEqual(externals.update_plugins(self.root), ["demo 1.0.0 -> 1.1.0"])
        self.assertFalse(stale.exists())
        self.assertEqual((self.plugin()["tag"], self.plugin()["commit"]), ("pkg@1.1.0", commit))


class PluginReportTest(PluginsTestCase):
    def setUp(self):
        super().setUp()
        externals.update_plugins(self.root)

    def test_the_report_lists_the_release_and_the_manifest_versions(self):
        row = next(line for line in externals.render(externals.collect(self.root)).splitlines() if "`demo`" in line)
        self.assertIn("| plugin | 1.0.0 (manifests: Claude Code 9.1.0.0) |", row)
        self.assertIn(f"[`{self.plugin()['commit'][:7]}`](https://github.com/acme/demo/commit/", row)

    def test_each_agent_gets_its_own_marketplace(self):
        files = {str(path): json.loads(content) for path, content in externals.marketplaces(self.root).items()}
        self.assertEqual(
            files[".claude-plugin/marketplace.json"]["plugins"],
            [{"name": "demo", "source": "./plugins/external/demo", "description": "A demo plugin."}],
        )
        self.assertEqual(
            files[".agents/plugins/marketplace.json"]["plugins"][0]["source"],
            {"source": "local", "path": "./plugins/external/demo"},
        )
        self.assertEqual(
            sorted(files[".agents/plugins/marketplace.json"]["plugins"][0]), ["category", "name", "policy", "source"]
        )
        self.assertEqual(files[".cursor-plugin/marketplace.json"]["plugins"][0]["source"], "plugins/external/demo")
        self.assertEqual(files[".cursor-plugin/marketplace.json"]["owner"], {"name": "someone"})

    def test_a_plugin_is_only_listed_for_the_agents_it_targets(self):
        self.config["plugins"][0]["agents"] = ["claude"]
        self.config["plugins"][0]["commit"] = self.plugin()["commit"]
        self.write_config()
        files = {str(path): json.loads(content) for path, content in externals.marketplaces(self.root).items()}
        self.assertEqual(len(files[".claude-plugin/marketplace.json"]["plugins"]), 1)
        self.assertEqual(files[".agents/plugins/marketplace.json"]["plugins"], [])
        self.assertEqual(files[".cursor-plugin/marketplace.json"]["plugins"], [])

    def test_generate_writes_the_marketplaces_and_check_agrees(self):
        self.assertEqual(self.run_main("generate"), 0)
        self.assertTrue((self.root / ".agents/plugins/marketplace.json").is_file())
        self.assertEqual(self.run_main("check"), 0)

    def test_check_fails_on_a_hand_edited_marketplace(self):
        self.run_main("generate")
        (self.root / ".cursor-plugin/marketplace.json").write_text("{}\n")
        self.assertIn(".cursor-plugin/marketplace.json is out of date", " ".join(externals.drift(self.root)))

    def test_check_fails_on_an_undeclared_plugin_copy(self):
        self.run_main("generate")
        (self.root / externals.PLUGINS_DIR / "stray").mkdir()
        self.assertIn("stray: present", " ".join(externals.drift(self.root)))

    def cli_answers(self, stdout: str):
        answer = subprocess.CompletedProcess([], 0, stdout=stdout)
        return mock.patch.object(externals.subprocess, "run", return_value=answer)

    def test_claude_states(self):
        listing = json.dumps([{"id": "demo@market", "version": "9.1.0.0"}])
        with self.cli_answers(listing):
            self.assertEqual(externals.claude_plugin_state("demo@market", "9.1.0.0"), "ok")
            self.assertEqual(externals.claude_plugin_state("demo@market", "9.2"), "DIFFERS (9.1.0.0)")
            self.assertEqual(externals.claude_plugin_state("other@market", "1"), "MISSING")

    def test_codex_states(self):
        listing = "PLUGIN  STATUS  VERSION  SOURCE\ndemo@market  installed, enabled  1.7.2  /somewhere\nidle@market  not installed    /elsewhere\n"
        with self.cli_answers(listing):
            self.assertEqual(externals.codex_plugin_state("demo@market", "1.7.2"), "ok")
            self.assertEqual(externals.codex_plugin_state("demo@market", "1.8.0"), "DIFFERS")
            self.assertEqual(externals.codex_plugin_state("idle@market", "1.7.2"), "MISSING")
            self.assertEqual(externals.codex_plugin_state("gone@market", "1.7.2"), "MISSING")

    def test_a_state_that_cannot_be_read_is_not_checked(self):
        with mock.patch.object(externals.subprocess, "run", side_effect=FileNotFoundError):
            self.assertEqual(externals.claude_plugin_state("demo@market", "1"), "not checked")
            self.assertEqual(externals.codex_plugin_state("demo@market", "1"), "not checked")

    def test_codex_is_read_with_the_program_found_for_it(self):
        with self.cli_answers("demo@market  installed, enabled  1.7.2  /somewhere\n") as run:
            state = externals.codex_plugin_state("demo@market", "1.7.2", "/app/bin/codex")
        self.assertEqual(state, "ok")
        self.assertEqual(run.call_args.args[0], ["/app/bin/codex", "plugin", "list"])

    def test_the_table_shows_an_absent_agent_as_not_installed(self):
        externals.update_plugins(self.root)
        environment = {"NEO_AGENTS": "cursor", "CURSOR_HOME": str(self.home)}
        unread = mock.Mock(side_effect=AssertionError("an absent agent was asked for its plugins"))
        with (
            mock.patch.dict(os.environ, environment),
            mock.patch.object(externals, "claude_plugin_state", unread),
            mock.patch.object(externals, "codex_plugin_state", unread),
        ):
            lines = externals.versions(self.root).splitlines()
        self.assertEqual(
            cells(lines[-1]), ["demo", "1.0.0", "not installed", "not installed", "MISSING"]
        )

    def test_cursor_copy_states(self):
        local = self.home / "plugins/local/demo"
        commit = self.plugin()["commit"]
        self.assertEqual(externals.cursor_plugin_state(local, commit), "MISSING")
        local.mkdir(parents=True)
        self.assertEqual(externals.cursor_plugin_state(local, commit), f"OUTSIDE NEO ({externals.UNDECLARED})")
        (local / externals.INSTALL_MARKER).write_text("0000000\n")
        self.assertEqual(externals.cursor_plugin_state(local, commit), "BEHIND")
        (local / externals.INSTALL_MARKER).write_text(commit + "\n")
        self.assertEqual(externals.cursor_plugin_state(local, commit), "ok")


if __name__ == "__main__":
    unittest.main()

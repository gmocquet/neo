"""Tests for externals.py, on throwaway directories only."""

import contextlib
import io
import json
import os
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
        self.assertIn("from-git: locked", " ".join(externals.drift(self.root)))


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
        environment = {"CLAUDE_SKILLS_DIR": str(claude), "AGENTS_SKILLS_DIR": str(agents)}
        with mock.patch.dict(os.environ, environment):
            lines = externals.versions(self.root).splitlines()
        self.assertEqual(lines[0].split()[:2], ["NAME", "REPOSITORY"])
        self.assertEqual(lines[1].split(), ["from-git", COMMIT[:7], "ok", "MISSING"])
        self.assertEqual(lines[2].split(), ["from-site", "3.4.0", "MISSING", "MISSING"])


if __name__ == "__main__":
    unittest.main()

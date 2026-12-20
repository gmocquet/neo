"""Tests for release.py: no GitHub, no network, and git only in a throwaway repository."""

import json
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

import release

REPO_ROOT = Path(__file__).resolve().parent.parent
HEADER = "# Changelog\n\nWritten by the release workflow.\n"


def commit(message: str) -> dict:
    return {"commit": {"message": message}}


class IncrementTest(unittest.TestCase):
    def test_fixes_only(self):
        messages = ["fix(hooks): handle a missing file", "docs: describe it", "chore: tidy"]
        self.assertEqual(release.increment(messages), "patch")

    def test_one_feature_among_other_commits(self):
        messages = ["fix: a", "feat(neo): add a command", "test: cover it"]
        self.assertEqual(release.increment(messages), "minor")

    def test_breaking_change_marked_in_the_subject(self):
        self.assertEqual(release.increment(["fix: a", "feat(skills)!: move every path"]), "major")
        self.assertEqual(release.increment(["refactor!: drop the old layout"]), "major")

    def test_breaking_change_marked_in_the_body(self):
        message = "feat: new layout\n\nBREAKING CHANGE: every skill path changes"
        self.assertEqual(release.increment(["fix: a", message]), "major")
        self.assertEqual(release.increment(["fix: a\n\nBREAKING-CHANGE: also accepted"]), "major")

    def test_commit_outside_the_conventional_format(self):
        self.assertEqual(release.increment(["Update the readme", "wip"]), "patch")

    def test_the_word_feature_alone_is_not_a_feature(self):
        self.assertEqual(release.increment(["feature: not a conventional type", "feat without colon"]), "patch")

    def test_a_breaking_mention_inside_a_sentence_is_not_a_footer(self):
        self.assertEqual(release.increment(["docs: explain what a BREAKING CHANGE: footer does"]), "patch")


class NextVersionTest(unittest.TestCase):
    def test_first_release(self):
        for messages in (["fix: a"], ["feat: b"], ["feat!: c"]):
            self.assertEqual(release.next_version([], messages), "v0.0.1")

    def test_patch_minor_and_major(self):
        tags = ["v0.3.0", "v0.3.1", "v0.2.9"]
        self.assertEqual(release.next_version(tags, ["fix: a"]), "v0.3.2")
        self.assertEqual(release.next_version(tags, ["fix: a", "feat: b"]), "v0.4.0")
        self.assertEqual(release.next_version(tags, ["feat!: c"]), "v1.0.0")

    def test_versions_compare_as_numbers(self):
        self.assertEqual(release.next_version(["v0.9.0", "v0.10.0"], ["fix: a"]), "v0.10.1")

    def test_unrelated_tags_are_ignored(self):
        tags = ["v1", "release-9.9.9", "v2.0.0-rc.1", "9.9.9", "nightly", "v0.1.0"]
        self.assertEqual(release.next_version(tags, ["fix: a"]), "v0.1.1")

    def test_only_unrelated_tags_means_first_release(self):
        self.assertEqual(release.next_version(["nightly", "v2.0.0-rc.1"], ["feat: a"]), "v0.0.1")


class ChangelogTest(unittest.TestCase):
    def section(self, version: str, body: str = "### Fixes\n- fix: a") -> str:
        return release.section(version, "2026-12-20", "fix: a thing", "30", "https://example.test/30", body)

    def test_a_section_names_the_version_the_date_and_the_pull_request(self):
        text = self.section("v0.0.1")
        self.assertTrue(text.startswith("## v0.0.1 — 2026-12-20\n\nfix: a thing ([#30](https://example.test/30))\n\n"))
        self.assertTrue(text.endswith("### Fixes\n- fix: a\n"))

    def test_an_empty_list_still_makes_a_section(self):
        self.assertIn("- No commit listed.", self.section("v0.0.1", body="\n"))

    def test_first_section(self):
        changelog = release.insert_section(HEADER, "v0.0.1", self.section("v0.0.1"))
        self.assertTrue(changelog.startswith(HEADER + "\n## v0.0.1 — "))

    def test_a_new_section_goes_above_the_earlier_ones(self):
        first = release.insert_section(HEADER, "v0.0.1", self.section("v0.0.1"))
        second = release.insert_section(first, "v0.0.2", self.section("v0.0.2"))
        self.assertLess(second.index("## v0.0.2 "), second.index("## v0.0.1 "))
        self.assertTrue(second.endswith(first.removeprefix(HEADER + "\n")))

    def test_the_same_version_written_twice_keeps_one_section(self):
        once = release.insert_section(HEADER, "v0.0.1", self.section("v0.0.1"))
        once = release.insert_section(once, "v0.0.2", self.section("v0.0.2"))
        twice = release.insert_section(once, "v0.0.2", self.section("v0.0.2", "### Fixes\n- fix: rewritten"))
        self.assertEqual(twice.count("## v0.0.2 "), 1)
        self.assertIn("- fix: rewritten", twice)
        self.assertEqual(twice.count("## v0.0.1 "), 1)

    def test_a_version_is_not_confused_with_one_it_prefixes(self):
        changelog = release.insert_section(HEADER, "v0.0.10", self.section("v0.0.10"))
        changelog = release.insert_section(changelog, "v0.0.1", self.section("v0.0.1"))
        self.assertEqual(changelog.count("## v0.0.10 "), 1)

    def test_the_repository_changelog_starts_with_a_header_and_no_section(self):
        header = (REPO_ROOT / release.CHANGELOG).read_text().split("\n## ", 1)[0]
        self.assertTrue(header.startswith("# Changelog\n"))
        self.assertIn("do not edit it by hand", header)


class ReleasedOnceTest(unittest.TestCase):
    """Reads the pull requests already released from a throwaway repository."""

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.repository = temporary.name
        self.git("init", "--quiet", "--initial-branch", "main")

    def git(self, *args: str) -> str:
        # A fixed identity and no signing: the machine's own git settings must not apply.
        settings = ["-c", "user.name=test", "-c", "user.email=test@test.local"]
        settings += ["-c", "commit.gpgsign=false", "-c", "tag.gpgsign=false"]
        return subprocess.run(
            ["git", "-C", self.repository, *settings, *args], check=True, capture_output=True, text=True
        ).stdout

    def add_commit(self, *message: str):
        arguments = [part for line in message for part in ("-m", line)]
        self.git("commit", "--quiet", "--allow-empty", *arguments)

    def test_release_commits_record_their_pull_request(self):
        self.add_commit("feat: a thing (#30)")
        self.add_commit("chore(release): v0.0.1", "Pull-Request: #30")
        self.add_commit("feat: another thing (#32)")
        self.add_commit("[skip ci] chore(release): v0.1.0", "Pull-Request: #32")
        self.add_commit("fix: mention Pull-Request: #99 inside a sentence (#31)")
        self.assertEqual(release.released_pull_requests(self.git("log", "--format=%B")), {30, 32})

    def test_no_release_yet(self):
        self.add_commit("feat: a thing (#30)")
        self.assertEqual(release.released_pull_requests(self.git("log", "--format=%B")), set())


class PlanTest(unittest.TestCase):
    SHA = "a" * 40

    def setUp(self):
        self.pull = {
            "number": 30,
            "title": "feat(neo):  add a   command",
            "html_url": "https://example.test/pull/30",
            "merged_at": "2026-12-20T10:00:00Z",
            "merge_commit_sha": self.SHA,
            "base": {"sha": "b" * 40},
            "head": {"sha": "c" * 40},
        }
        self.commits = [commit("fix: a"), commit("feat: b"), commit("docs: c")]
        self.tags = "v0.3.1\n"
        self.log = "[skip ci] chore(release): v0.3.1\n\nPull-Request: #29\n"
        self.asked = []

    def api(self, path: str, paginate: bool = False):
        self.asked.append(path)
        if path.endswith("/pulls") and "/commits/" in path:
            return [self.pull] if self.pull else []
        if path.endswith("/commits"):
            return self.commits
        return self.pull

    def git(self, *args: str) -> str:
        return self.tags if args[0] == "tag" else self.log

    def plan(self, number=None) -> dict:
        return release.plan("someone/somewhere", self.SHA, number, api=self.api, run_git=self.git)

    def test_a_merged_pull_request_is_released_from_all_its_commits(self):
        self.assertEqual(
            self.plan(),
            {
                "release": "true",
                "version": "v0.4.0",
                "pr": "30",
                "title": "feat(neo): add a command",
                "url": "https://example.test/pull/30",
                "base": "b" * 40,
                "head": "c" * 40,
            },
        )
        self.assertIn("repos/someone/somewhere/pulls/30/commits", self.asked)

    def test_the_strongest_commit_decides_whatever_the_title_says(self):
        self.pull["title"] = "docs: only a title"
        self.commits = [commit("docs: a"), commit("fix!: b")]
        self.assertEqual(self.plan()["version"], "v1.0.0")

    def test_a_commit_without_pull_request_is_not_released(self):
        self.pull = None
        decision = self.plan()
        self.assertEqual(decision["release"], "false")
        self.assertIn("does not come from a pull request", decision["reason"])

    def test_a_pull_request_merged_as_another_commit_is_not_this_one(self):
        self.pull["merge_commit_sha"] = "d" * 40
        self.assertEqual(self.plan()["release"], "false")

    def test_a_pull_request_already_released_is_not_released_again(self):
        self.log += "\n[skip ci] chore(release): v0.3.2\n\nPull-Request: #30\n"
        decision = self.plan()
        self.assertEqual(decision["release"], "false")
        self.assertIn("already released", decision["reason"])

    def test_a_named_pull_request_is_released_whatever_the_commit(self):
        self.pull["merge_commit_sha"] = "d" * 40
        self.assertEqual(self.plan(number=30)["version"], "v0.4.0")
        self.assertIn("repos/someone/somewhere/pulls/30", self.asked)

    def test_a_named_pull_request_that_is_not_merged_is_refused(self):
        self.pull["merged_at"] = None
        self.assertIn("not merged", self.plan(number=30)["reason"])


class ArchiveTest(unittest.TestCase):
    def run_with(self, changes, failing=()):
        calls = []

        def run(command, **_):
            calls.append(command[1:])
            if command[1] == "archive" and command[2] in failing:
                raise subprocess.CalledProcessError(1, command)
            return subprocess.CompletedProcess(command, 0, stdout=json.dumps({"changes": changes}))

        return calls, run

    def test_a_change_with_every_task_complete_is_archived(self):
        calls, run = self.run_with([{"name": "done", "completedTasks": 4, "totalTasks": 4}])
        self.assertEqual(release.archive_completed(run), ["done"])
        self.assertIn(["archive", "done", "--yes"], calls)
        self.assertIn(["validate", "--all", "--strict"], calls)

    def test_a_change_in_progress_is_left_open(self):
        changes = [
            {"name": "in-progress", "completedTasks": 3, "totalTasks": 4},
            {"name": "no-task-yet", "completedTasks": 0, "totalTasks": 0},
        ]
        calls, run = self.run_with(changes)
        self.assertEqual(release.archive_completed(run), [])
        self.assertEqual(calls, [["list", "--json"]])

    def test_a_failing_archive_stops_everything(self):
        changes = [
            {"name": "a-fails", "completedTasks": 1, "totalTasks": 1},
            {"name": "b-never-reached", "completedTasks": 1, "totalTasks": 1},
        ]
        calls, run = self.run_with(changes, failing=["a-fails"])
        with self.assertRaises(subprocess.CalledProcessError):
            release.archive_completed(run)
        self.assertNotIn(["archive", "b-never-reached", "--yes"], calls)


class ChangelogConfigurationTest(unittest.TestCase):
    """The configuration given to the Release Changelog Builder action."""

    def setUp(self):
        self.configuration = json.loads((REPO_ROOT / ".github/release-changelog.json").read_text())
        self.extractor = self.configuration["label_extractor"][0]
        guidelines = (REPO_ROOT / "AGENTS.md").read_text()
        self.types = re.findall(r"`(\w+)`", re.search(r"^- Types: (.+)$", guidelines, re.MULTILINE)[1])

    def label(self, subject: str) -> str | None:
        match = re.match(self.extractor["pattern"], subject)
        return match.expand(self.extractor["target"].replace("$", "\\")) if match else None

    def test_every_commit_type_of_the_project_has_a_category(self):
        categorized = {label for category in self.configuration["categories"] for label in category["labels"]}
        self.assertTrue(self.types)
        for commit_type in self.types:
            with self.subTest(type=commit_type):
                self.assertEqual(self.label(f"{commit_type}(scope): a subject"), commit_type)
                self.assertEqual(self.label(f"{commit_type}!: a `subject`"), commit_type)
                self.assertIn(commit_type, categorized)

    def test_a_commit_outside_the_format_is_still_listed(self):
        self.assertIsNone(self.label("Update the readme"))
        self.assertIn("#{{UNCATEGORIZED}}", self.configuration["template"])

    def test_entries_are_read_from_the_commit_subject(self):
        self.assertEqual(self.extractor["on_property"], "title")
        self.assertEqual(self.configuration["commit_template"], "- #{{TITLE}}")


if __name__ == "__main__":
    unittest.main()

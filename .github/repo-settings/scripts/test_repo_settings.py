"""Tests for repo_settings.py. GitHub and ssh-keygen are replaced by an in-memory stand-in:
nothing reaches the network, no real key is generated and no real secret is written."""

import contextlib
import io
import json
import re
import subprocess
import unittest
from pathlib import Path
from unittest import mock

import jsonschema

import repo_settings

REPO = "someone/somewhere"
PRIVATE = "-----BEGIN OPENSSH PRIVATE KEY-----\nPRIVATE-HALF-NEVER-SHOWN\n-----END OPENSSH PRIVATE KEY-----\n"
PUBLIC = "ssh-ed25519 AAAAC3PUBLICHALF neo-release"
DECLARED = {"title": "neo-release", "read_only": False, "secret": "NEO_RELEASE_KEY"}
WORKFLOWS = Path(__file__).resolve().parents[2] / "workflows"


class FakeHost:
    """Answers the `gh` and `ssh-keygen` commands the tool runs, and records every call."""

    def __init__(self, keys=(), secrets=(), secrets_allowed=True, secret_write_fails=False):
        self.keys = [dict(key) for key in keys]
        self.secrets = set(secrets)
        self.secrets_allowed = secrets_allowed
        self.secret_write_fails = secret_write_fails
        self.calls = []
        self.key_files = []
        self.next_id = 100

    def run(self, cmd, **kwargs):
        self.calls.append((list(cmd), kwargs.get("input")))
        if cmd[0] == "ssh-keygen":
            path = Path(cmd[cmd.index("-f") + 1])
            self.key_files.append(path)
            path.write_text(PRIVATE)
            path.with_suffix(".pub").write_text(PUBLIC + "\n")
            return self.answer(cmd)
        if cmd[:3] == ["gh", "secret", "set"]:
            if self.secret_write_fails:
                return self.answer(cmd, 1, stderr="HTTP 403")
            self.secrets.add(cmd[3])
            return self.answer(cmd)
        return self.api(cmd, kwargs.get("input"))

    def api(self, cmd, body):
        method = cmd[cmd.index("--method") + 1] if "--method" in cmd else "GET"
        path = next(part for part in cmd[2:] if part.startswith("repos/"))
        resource = path.removeprefix(f"repos/{REPO}/")
        if resource.startswith("actions/secrets"):
            if not self.secrets_allowed:
                return self.answer(cmd, 1, stderr="gh: Resource not accessible (HTTP 403)")
            name = resource.rsplit("/", 1)[1]
            if name == "public-key" or name in self.secrets:
                return self.answer(cmd, stdout="{}")
            return self.answer(cmd, 1, stderr="gh: Not Found (HTTP 404)")
        if resource == "keys" and method == "GET":
            return self.answer(cmd, stdout=json.dumps(self.keys))
        if resource == "keys" and method == "POST":
            key = {"id": self.next_id, **json.loads(body)}
            self.next_id += 1
            self.keys.append(key)
            return self.answer(cmd, stdout=json.dumps(key))
        if resource.startswith("keys/") and method == "DELETE":
            self.keys = [key for key in self.keys if str(key["id"]) != resource.split("/")[1]]
            return self.answer(cmd)
        raise AssertionError(f"unexpected call: {cmd}")

    @staticmethod
    def answer(cmd, code=0, stdout="", stderr=""):
        return subprocess.CompletedProcess(cmd, code, stdout=stdout, stderr=stderr)

    def generated(self):
        return sum(1 for cmd, _ in self.calls if cmd[0] == "ssh-keygen")


class DeployKeyTestCase(unittest.TestCase):
    def apply(self, host, declared=DECLARED):
        """Run the deploy-key part of apply; return what it printed and the exit message, if any."""
        output = io.StringIO()
        failure = None
        with mock.patch.object(repo_settings.subprocess, "run", side_effect=host.run):
            with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
                try:
                    repo_settings.apply_deploy_keys(REPO, [declared])
                except SystemExit as stop:
                    failure = str(stop.code)
        return output.getvalue(), failure

    @staticmethod
    def existing(read_only=False):
        return {"id": 7, "title": "neo-release", "read_only": read_only, "key": "ssh-ed25519 OLD"}


class SchemaTest(unittest.TestCase):
    def setUp(self):
        self.schema = json.loads(repo_settings.SCHEMA.read_text())
        self.settings = json.loads(repo_settings.SETTINGS.read_text())

    def validate(self, deploy_key):
        jsonschema.validate({**self.settings, "deploy_keys": [deploy_key]}, self.schema)

    def test_the_repository_settings_are_valid(self):
        jsonschema.validate(self.settings, self.schema)

    def test_a_declaration_by_name_is_valid(self):
        self.validate(DECLARED)

    def test_key_material_cannot_be_declared(self):
        for field in ("key", "private_key", "value"):
            with self.subTest(field=field), self.assertRaises(jsonschema.ValidationError):
                self.validate({**DECLARED, field: PRIVATE})

    def test_a_secret_name_github_refuses_is_rejected(self):
        for name in ("GITHUB_RELEASE_KEY", "lowercase", "1STARTS_WITH_DIGIT", "WITH-DASH"):
            with self.subTest(name=name), self.assertRaises(jsonschema.ValidationError):
                self.validate({**DECLARED, "secret": name})

    def test_every_field_is_required(self):
        for field in DECLARED:
            partial = {key: value for key, value in DECLARED.items() if key != field}
            with self.subTest(missing=field), self.assertRaises(jsonschema.ValidationError):
                self.validate(partial)


class GenerationTest(DeployKeyTestCase):
    def test_neither_exists(self):
        host = FakeHost()
        self.apply(host)
        self.assertEqual([(key["title"], key["read_only"]) for key in host.keys], [("neo-release", False)])
        self.assertEqual(host.keys[0]["key"], PUBLIC)
        self.assertEqual(host.secrets, {"NEO_RELEASE_KEY"})

    def test_both_exist(self):
        host = FakeHost(keys=[self.existing()], secrets=["NEO_RELEASE_KEY"])
        self.apply(host)
        self.assertEqual(host.generated(), 0)
        self.assertEqual(host.keys, [self.existing()])

    def test_applied_twice(self):
        host = FakeHost()
        self.apply(host)
        self.apply(host)
        self.assertEqual(host.generated(), 1)
        self.assertEqual(len(host.keys), 1)

    def test_secret_deleted(self):
        host = FakeHost(keys=[self.existing()])
        self.apply(host)
        self.assertEqual([key["key"] for key in host.keys], [PUBLIC])
        self.assertEqual(host.secrets, {"NEO_RELEASE_KEY"})

    def test_deploy_key_deleted(self):
        host = FakeHost(secrets=["NEO_RELEASE_KEY"])
        self.apply(host)
        self.assertEqual([key["key"] for key in host.keys], [PUBLIC])
        self.assertIn((["gh", "secret", "set", "NEO_RELEASE_KEY", "--repo", REPO], PRIVATE), host.calls)

    def test_a_key_with_the_wrong_access_level_is_replaced(self):
        host = FakeHost(keys=[self.existing(read_only=True)], secrets=["NEO_RELEASE_KEY"])
        self.apply(host)
        self.assertEqual([(key["key"], key["read_only"]) for key in host.keys], [(PUBLIC, False)])

    def test_other_deploy_keys_are_left_alone(self):
        other = {"id": 3, "title": "someone-else", "read_only": True, "key": "ssh-ed25519 OTHER"}
        host = FakeHost(keys=[other])
        self.apply(host)
        self.assertIn(other, host.keys)


class PermissionTest(DeployKeyTestCase):
    def test_a_token_without_the_secrets_permission_changes_nothing(self):
        host = FakeHost(keys=[self.existing()], secrets_allowed=False)
        _, failure = self.apply(host)
        self.assertIn("Secrets", failure)
        self.assertEqual(host.keys, [self.existing()])
        self.assertEqual(host.generated(), 0)

    def test_a_failed_secret_write_leaves_no_key_behind(self):
        host = FakeHost(secret_write_fails=True)
        _, failure = self.apply(host)
        self.assertIn("Secrets", failure)
        self.assertEqual(host.keys, [])
        self.assertEqual(host.secrets, set())


class ExposureTest(DeployKeyTestCase):
    def assert_never_exposed(self, host, output, failure):
        self.assertNotIn("PRIVATE-HALF", output + (failure or ""))
        for cmd, _ in host.calls:
            self.assertNotIn("PRIVATE-HALF", " ".join(cmd))
        carriers = [cmd for cmd, sent in host.calls if sent and "PRIVATE-HALF" in sent]
        self.assertTrue(all(cmd[:3] == ["gh", "secret", "set"] for cmd in carriers))
        for path in host.key_files:
            self.assertFalse(path.exists() or path.with_suffix(".pub").exists() or path.parent.exists())

    def test_after_a_generation(self):
        host = FakeHost()
        output, failure = self.apply(host)
        self.assertEqual(len(host.key_files), 1)
        self.assert_never_exposed(host, output, failure)

    def test_after_a_failure(self):
        host = FakeHost(secret_write_fails=True)
        output, failure = self.apply(host)
        self.assertEqual(len(host.key_files), 1)
        self.assert_never_exposed(host, output, failure)

    def test_the_private_key_is_sent_on_standard_input(self):
        host = FakeHost()
        self.apply(host)
        self.assertIn((["gh", "secret", "set", "NEO_RELEASE_KEY", "--repo", REPO], PRIVATE), host.calls)


class DriftTest(DeployKeyTestCase):
    def live(self, host):
        with mock.patch.object(repo_settings.subprocess, "run", side_effect=host.run):
            return repo_settings.live_deploy_keys(REPO, [DECLARED])

    def test_key_and_secret_present_match_the_declaration(self):
        host = FakeHost(keys=[self.existing()], secrets=["NEO_RELEASE_KEY"])
        self.assertEqual(self.live(host), [DECLARED])

    def test_a_missing_secret_shows_as_drift(self):
        host = FakeHost(keys=[self.existing()])
        self.assertEqual(self.live(host), [{"title": "neo-release", "read_only": False}])

    def test_a_missing_key_shows_as_drift(self):
        self.assertEqual(self.live(FakeHost(secrets=["NEO_RELEASE_KEY"])), [])

    def test_no_key_material_is_reported(self):
        host = FakeHost(keys=[self.existing()], secrets=["NEO_RELEASE_KEY"])
        self.assertNotIn("ssh-ed25519", json.dumps(self.live(host)))

    def test_bypass_actors_compare_in_a_stable_order(self):
        role = {"actor_id": 2, "actor_type": "RepositoryRole", "bypass_mode": "pull_request"}
        key = {"actor_id": None, "actor_type": "DeployKey", "bypass_mode": "always"}
        one = repo_settings.strip_ruleset({"name": "main", "bypass_actors": [role, key]})
        other = repo_settings.strip_ruleset({"name": "main", "bypass_actors": [key, role]})
        self.assertEqual(one, other)


class DeclaredSettingsTest(unittest.TestCase):
    """What the release relies on, read from the settings file of this repository."""

    def setUp(self):
        self.settings = repo_settings.declared_settings()

    def test_squash_is_the_only_merge_method(self):
        repository = self.settings["repository"]
        self.assertTrue(repository["allow_squash_merge"])
        self.assertFalse(repository["allow_merge_commit"])
        self.assertFalse(repository["allow_rebase_merge"])
        for ruleset in self.settings["rulesets"]:
            for rule in ruleset["rules"]:
                if rule["type"] == "pull_request":
                    self.assertEqual(rule["parameters"]["allowed_merge_methods"], ["squash"])

    def test_the_squash_commit_is_the_pull_request_title_alone(self):
        repository = self.settings["repository"]
        self.assertEqual(repository["squash_merge_commit_title"], "PR_TITLE")
        self.assertEqual(repository["squash_merge_commit_message"], "BLANK")

    def test_no_setting_github_ignores_is_managed(self):
        for ignored in ("has_downloads", "allow_forking"):
            with self.subTest(setting=ignored):
                self.assertNotIn(ignored, repo_settings.REPOSITORY_KEYS)
                self.assertNotIn(ignored, self.settings["repository"])

    def test_every_declared_repository_setting_is_managed(self):
        self.assertEqual(set(self.settings["repository"]) - set(repo_settings.REPOSITORY_KEYS), set())

    def test_the_release_key_is_declared_and_may_bypass_the_ruleset(self):
        self.assertIn(DECLARED, self.settings["deploy_keys"])
        actors = [actor for ruleset in self.settings["rulesets"] for actor in ruleset["bypass_actors"]]
        self.assertIn({"actor_id": None, "actor_type": "DeployKey", "bypass_mode": "always"}, actors)


class WorkflowTest(unittest.TestCase):
    """The workflow that provisions keys, read as text: no YAML parser is needed for these checks."""

    def setUp(self):
        self.text = (WORKFLOWS / "repo-settings.yml").read_text()
        self.triggers = self.text.split("\non:\n", 1)[1].split("\npermissions:", 1)[0]

    def test_it_runs_for_pushes_and_by_hand_only(self):
        events = re.findall(r"^  (\w+):", self.triggers, re.MULTILINE)
        self.assertEqual(sorted(events), ["push", "workflow_dispatch"])

    def test_settings_are_applied_one_run_at_a_time(self):
        self.assertRegex(self.text, r"concurrency:\n\s+group: repo-settings\n")


if __name__ == "__main__":
    unittest.main()

#!/usr/bin/env python3
"""Export and apply the GitHub repository configuration as code.

Source of truth: ``.github/repo-settings/repo-settings.json`` — four sections:
``repository`` (subset of the REST "Update a repository" body), ``rulesets``
(createable ruleset bodies), ``collaborators`` (outside collaborators) and
``deploy_keys`` (deploy keys generated here, declared by name only).

All API access goes through the ``gh`` CLI, which must be authenticated (locally
via ``gh auth``, in CI via the ``GH_TOKEN`` env var holding a PAT with the
Administration permission — required to read/write rulesets and deploy keys —
and, when a deploy key is declared, the Secrets permission).

A declared deploy key is generated when the key or its Actions secret is
missing: the public half is registered on the repository, the private half goes
straight into the secret. It is never printed, never passed as an argument and
never written anywhere but a temporary directory removed before returning.

Subcommands:
  export    Read the live repo and (over)write repo-settings.json.
  validate  Validate repo-settings.json against repo-settings.schema.json.
  diff      Show drift between repo-settings.json and the live repo (exit 0).
  apply     Validate, then push repo-settings.json to the repo via the API.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

import jsonschema

ROOT = Path(__file__).resolve().parent.parent
SETTINGS = ROOT / "repo-settings.json"
SCHEMA = ROOT / "repo-settings.schema.json"
DEFAULT_REPO = "gmocquet/neo"

# Managed keys of the "Update a repository" API body. Null-valued live keys are
# omitted from the export so apply never clears an unset field.
# `allow_forking` is intentionally excluded: GitHub rejects it via PATCH on
# public or user-owned repositories ("Allow forks setting can only be changed on
# org-owned private repositories", HTTP 422), and a PATCH is atomic.
# `has_downloads` is excluded too: GitHub accepts it and keeps reporting false,
# so declaring it true showed as drift that no apply could ever remove.
REPOSITORY_KEYS = [
    "description",
    "homepage",
    "default_branch",
    "visibility",
    "has_issues",
    "has_projects",
    "has_wiki",
    "has_discussions",
    "is_template",
    "web_commit_signoff_required",
    "allow_squash_merge",
    "allow_merge_commit",
    "allow_rebase_merge",
    "allow_auto_merge",
    "delete_branch_on_merge",
    "allow_update_branch",
    "squash_merge_commit_title",
    "squash_merge_commit_message",
    "merge_commit_title",
    "merge_commit_message",
]

# Server-generated ruleset fields dropped on export (not part of the createable body).
RULESET_SERVER_FIELDS = [
    "id",
    "node_id",
    "source",
    "source_type",
    "created_at",
    "updated_at",
    "_links",
    "current_user_can_bypass",
]
RULESET_BODY_FIELDS = ["name", "target", "enforcement", "conditions", "rules", "bypass_actors"]

SECTIONS = ["repository", "rulesets", "collaborators", "deploy_keys"]
SECRETS_PERMISSION = (
    "The token cannot reach the Actions secrets of {repo}: give it the Secrets "
    "permission (read and write) in addition to Administration."
)


def gh_api(path: str, method: str = "GET", body: dict | None = None) -> Any:
    """Call the GitHub API through `gh api` and return the parsed JSON (or None)."""
    cmd = ["gh", "api", "--method", method, path]
    if body is not None:
        cmd += ["--input", "-"]
    proc = subprocess.run(
        cmd,
        text=True,
        input=json.dumps(body) if body is not None else None,
        capture_output=True,
    )
    if proc.returncode:
        sys.exit(f"gh api {method} {path} failed:\n{proc.stderr.strip()}")
    out = proc.stdout.strip()
    return json.loads(out) if out else None


def owner_login(repo: str) -> str:
    return repo.split("/", 1)[0]


# --- read the live repository into the managed shape ------------------------


def live_repository(repo: str) -> dict:
    data = gh_api(f"repos/{repo}")
    return {k: data[k] for k in REPOSITORY_KEYS if data.get(k) is not None}


def strip_ruleset(ruleset: dict) -> dict:
    body = {k: ruleset[k] for k in RULESET_BODY_FIELDS if k in ruleset}
    # GitHub returns bypass actors in its own order: compare them in a stable one.
    if "bypass_actors" in body:
        body["bypass_actors"] = sorted(
            body["bypass_actors"],
            key=lambda actor: (actor["actor_type"], actor.get("actor_id") or 0),
        )
    conditions = body.get("conditions")
    if isinstance(conditions, dict):
        ref = conditions.get("ref_name")
        if isinstance(ref, dict):
            ref.setdefault("include", [])
            ref.setdefault("exclude", [])
    return body


def live_rulesets(repo: str) -> list[dict]:
    listed = gh_api(f"repos/{repo}/rulesets") or []
    rulesets = [gh_api(f"repos/{repo}/rulesets/{item['id']}") for item in listed]
    return [strip_ruleset(r) for r in sorted(rulesets, key=lambda r: r["name"])]


def live_collaborators(repo: str) -> list[dict]:
    owner = owner_login(repo)
    collaborators = gh_api(f"repos/{repo}/collaborators?affiliation=direct") or []
    return [
        {"username": c["login"], "permission": c["role_name"]}
        for c in sorted(collaborators, key=lambda c: c["login"])
        if c["login"] != owner
    ]


def secret_state(repo: str, name: str) -> str:
    """Return present, missing or unreadable for an Actions secret; its value is never readable."""
    proc = subprocess.run(
        ["gh", "api", f"repos/{repo}/actions/secrets/{name}"], text=True, capture_output=True
    )
    if proc.returncode == 0:
        return "present"
    return "missing" if "HTTP 404" in proc.stderr else "unreadable"


def live_deploy_keys(repo: str, declared: list[dict]) -> list[dict]:
    """Deploy keys in the declared shape; the secret name only appears when that secret exists."""
    secrets = {key["title"]: key["secret"] for key in declared}
    keys = []
    for key in sorted(gh_api(f"repos/{repo}/keys") or [], key=lambda k: k["title"]):
        entry = {"title": key["title"], "read_only": key["read_only"]}
        secret = secrets.get(key["title"])
        if secret and secret_state(repo, secret) == "present":
            entry["secret"] = secret
        keys.append(entry)
    return keys


def live_settings(repo: str, declared_keys: list[dict]) -> dict:
    settings = {
        "repository": live_repository(repo),
        "rulesets": live_rulesets(repo),
        "collaborators": live_collaborators(repo),
    }
    deploy_keys = live_deploy_keys(repo, declared_keys)
    if deploy_keys:
        settings["deploy_keys"] = deploy_keys
    return settings


# --- config file & schema ---------------------------------------------------


def declared_settings() -> dict:
    data = json.loads(SETTINGS.read_text())
    data.pop("$schema", None)
    return data


def validate() -> None:
    instance = json.loads(SETTINGS.read_text())
    schema = json.loads(SCHEMA.read_text())
    try:
        jsonschema.validate(instance=instance, schema=schema)
    except jsonschema.ValidationError as exc:
        sys.exit(f"Schema validation failed: {exc.message}")
    print(f"{SETTINGS.name}: valid")


def write_settings(settings: dict) -> None:
    doc = {"$schema": "./repo-settings.schema.json", **settings}
    SETTINGS.write_text(json.dumps(doc, indent=2, sort_keys=True, ensure_ascii=False) + "\n")


# --- subcommands ------------------------------------------------------------


def cmd_export(args: argparse.Namespace) -> int:
    declared_keys = declared_settings().get("deploy_keys", []) if SETTINGS.is_file() else []
    settings = live_settings(args.repo, declared_keys)
    # A deploy key is exported with the secret name it was declared with; one that is
    # not declared has none to record, so it is only named.
    secrets = {key["title"]: key["secret"] for key in declared_keys}
    live_keys = settings.pop("deploy_keys", [])
    managed = [
        {"title": key["title"], "read_only": key["read_only"], "secret": secrets[key["title"]]}
        for key in live_keys
        if key["title"] in secrets
    ]
    if managed:
        settings["deploy_keys"] = managed
    for key in live_keys:
        if key["title"] not in secrets:
            print(f"Not exported: deploy key '{key['title']}' is not declared in {SETTINGS.name}.")
    write_settings(settings)
    # Validate what we just wrote so a bad export fails loudly.
    validate()
    print(
        f"Exported {args.repo} to {SETTINGS.name}: "
        f"{len(settings['rulesets'])} ruleset(s), "
        f"{len(settings['collaborators'])} collaborator(s), "
        f"{len(settings.get('deploy_keys', []))} deploy key(s)."
    )
    return 0


def cmd_validate(args: argparse.Namespace) -> int:
    validate()
    return 0


def cmd_diff(args: argparse.Namespace) -> int:
    declared = declared_settings()
    declared["rulesets"] = [strip_ruleset(ruleset) for ruleset in declared.get("rulesets", [])]
    live = live_settings(args.repo, declared.get("deploy_keys", []))
    drift = {
        section: (live.get(section), declared.get(section))
        for section in SECTIONS
        if (live.get(section) or []) != (declared.get(section) or [])
    }
    if not drift:
        print(f"In sync: {args.repo} matches {SETTINGS.name}.")
        return 0
    print(f"Drift detected in {len(drift)} section(s) — repo vs {SETTINGS.name}:\n")
    for section, (live_value, declared_value) in drift.items():
        print(f"## {section}")
        print(f"  repo:   {json.dumps(live_value, sort_keys=True)}")
        print(f"  config: {json.dumps(declared_value, sort_keys=True)}\n")
    return args.check  # 0 unless --check


def apply_repository(repo: str, repository: dict) -> None:
    if repository:
        gh_api(f"repos/{repo}", method="PATCH", body=repository)
        print(f"  repository: patched {len(repository)} key(s).")


def apply_rulesets(repo: str, rulesets: list[dict]) -> None:
    existing = {r["name"]: r["id"] for r in (gh_api(f"repos/{repo}/rulesets") or [])}
    for ruleset in rulesets:
        name = ruleset["name"]
        if name in existing:
            gh_api(f"repos/{repo}/rulesets/{existing[name]}", method="PUT", body=ruleset)
            print(f"  ruleset '{name}': updated.")
        else:
            gh_api(f"repos/{repo}/rulesets", method="POST", body=ruleset)
            print(f"  ruleset '{name}': created.")


def apply_collaborators(repo: str, collaborators: list[dict], prune: bool) -> None:
    owner = owner_login(repo)
    for collaborator in collaborators:
        gh_api(
            f"repos/{repo}/collaborators/{collaborator['username']}",
            method="PUT",
            body={"permission": collaborator["permission"]},
        )
        print(f"  collaborator '{collaborator['username']}': ensured ({collaborator['permission']}).")
    if prune:
        declared = {c["username"] for c in collaborators}
        for existing in live_collaborators(repo):
            if existing["username"] not in declared and existing["username"] != owner:
                gh_api(f"repos/{repo}/collaborators/{existing['username']}", method="DELETE")
                print(f"  collaborator '{existing['username']}': removed (prune).")


def generate_deploy_key(repo: str, declared: dict) -> None:
    """Register a new key pair: public half as deploy key, private half in the Actions secret."""
    title, secret = declared["title"], declared["secret"]
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "key"
        subprocess.run(
            ["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", title, "-f", str(path)],
            check=True,
            capture_output=True,
        )
        created = gh_api(
            f"repos/{repo}/keys",
            method="POST",
            body={
                "title": title,
                "key": path.with_suffix(".pub").read_text().strip(),
                "read_only": declared["read_only"],
            },
        )
        # On standard input: never an argument, and nothing of it is echoed back.
        stored = subprocess.run(
            ["gh", "secret", "set", secret, "--repo", repo],
            text=True,
            input=path.read_text(),
            capture_output=True,
        )
    if stored.returncode:
        gh_api(f"repos/{repo}/keys/{created['id']}", method="DELETE")
        sys.exit(
            f"Storing the secret {secret} failed; the deploy key '{title}' was removed again.\n"
            + SECRETS_PERMISSION.format(repo=repo)
        )


def apply_deploy_keys(repo: str, deploy_keys: list[dict]) -> None:
    if not deploy_keys:
        return
    live = gh_api(f"repos/{repo}/keys") or []
    for declared in deploy_keys:
        title, secret = declared["title"], declared["secret"]
        existing = [key for key in live if key["title"] == title]
        state = secret_state(repo, secret)
        in_place = len(existing) == 1 and existing[0]["read_only"] == declared["read_only"]
        if in_place and state == "present":
            print(f"  deploy key '{title}': present, with its secret {secret}.")
            continue
        # Before anything changes: a token that cannot store the secret must not rotate the key.
        probe = subprocess.run(
            ["gh", "api", f"repos/{repo}/actions/secrets/public-key"],
            text=True,
            capture_output=True,
        )
        if state == "unreadable" or probe.returncode:
            sys.exit(SECRETS_PERMISSION.format(repo=repo))
        for key in existing:
            gh_api(f"repos/{repo}/keys/{key['id']}", method="DELETE")
        generate_deploy_key(repo, declared)
        print(f"  deploy key '{title}': generated; private half stored in the secret {secret}.")


def cmd_apply(args: argparse.Namespace) -> int:
    validate()
    declared = declared_settings()
    print(f"Applying {SETTINGS.name} to {args.repo}:")
    apply_repository(args.repo, declared.get("repository", {}))
    apply_rulesets(args.repo, declared.get("rulesets", []))
    apply_collaborators(args.repo, declared.get("collaborators", []), args.prune)
    apply_deploy_keys(args.repo, declared.get("deploy_keys", []))
    print("Done.")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument(
        "--repo", default=DEFAULT_REPO, help=f"owner/repo to act on (default: {DEFAULT_REPO})"
    )

    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("export", parents=[common], help="read the live repo and write repo-settings.json")
    sub.add_parser("validate", help="validate repo-settings.json against the JSON Schema")
    diff_parser = sub.add_parser(
        "diff", parents=[common], help="show drift between repo-settings.json and the live repo"
    )
    diff_parser.add_argument(
        "--check", action="store_true", help="exit non-zero if drift is found (for CI gating)"
    )
    apply_parser = sub.add_parser(
        "apply", parents=[common], help="validate, then push repo-settings.json to the repo"
    )
    apply_parser.add_argument(
        "--prune",
        action="store_true",
        help="also remove outside collaborators not declared in repo-settings.json",
    )

    args = parser.parse_args(argv)
    handlers = {
        "export": cmd_export,
        "validate": cmd_validate,
        "diff": cmd_diff,
        "apply": cmd_apply,
    }
    return handlers[args.command](args)


if __name__ == "__main__":
    raise SystemExit(main())

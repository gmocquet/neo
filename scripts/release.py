"""Decide and prepare the release of a pull request merged into main.

    release.py plan --repo OWNER/NAME --sha SHA [--pr N]   what to release, as key=value lines
    release.py changelog --version V --title T --pr N --url U --body-file F --notes-file F
    release.py archive                                     archive the completed OpenSpec changes

Used by .github/workflows/release.yml, which only wires these steps together:
every rule that decides a version, a changelog section or what gets archived
lives here, where it is tested without GitHub.
"""

import argparse
import json
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
CHANGELOG = Path("CHANGELOG.md")
OPENSPEC = Path("bin/openspec")
FIRST_VERSION = "v0.0.1"

VERSION_TAG = re.compile(r"v(\d+)\.(\d+)\.(\d+)")
CONVENTIONAL_SUBJECT = re.compile(r"(?P<type>[a-z]+)(\([^)\n]*\))?(?P<breaking>!)?: \S")
BREAKING_FOOTER = re.compile(r"^BREAKING[ -]CHANGE: ", re.MULTILINE)
RELEASED_PULL_REQUEST = re.compile(r"^Pull-Request: #(\d+)$", re.MULTILINE)


# --- version ---------------------------------------------------------------


def increment(messages: list[str]) -> str:
    """Return major, minor or patch: the strongest change among commit messages."""
    level = "patch"
    for message in messages:
        subject = CONVENTIONAL_SUBJECT.match(message)
        if (subject and subject["breaking"]) or BREAKING_FOOTER.search(message):
            return "major"
        if subject and subject["type"] == "feat":
            level = "minor"
    return level


def latest_version(tags: list[str]) -> tuple[int, int, int] | None:
    """Return the highest vX.Y.Z among tags; any other tag is ignored."""
    versions = [
        tuple(int(part) for part in match.groups())
        for tag in tags
        if (match := VERSION_TAG.fullmatch(tag.strip()))
    ]
    return max(versions, default=None)


def next_version(tags: list[str], messages: list[str]) -> str:
    latest = latest_version(tags)
    if latest is None:
        return FIRST_VERSION
    major, minor, patch = latest
    level = increment(messages)
    if level == "major":
        return f"v{major + 1}.0.0"
    if level == "minor":
        return f"v{major}.{minor + 1}.0"
    return f"v{major}.{minor}.{patch + 1}"


# --- what to release -------------------------------------------------------


def released_pull_requests(log: str) -> set[int]:
    """Return the pull requests recorded by release commits in a `git log --format=%B`."""
    return {int(number) for number in RELEASED_PULL_REQUEST.findall(log)}


def gh_api(path: str, paginate: bool = False):
    command = ["gh", "api", path]
    if paginate:
        command += ["--paginate", "--slurp"]
    answer = subprocess.run(command, check=True, capture_output=True, text=True).stdout
    data = json.loads(answer)
    return [item for page in data for item in page] if paginate else data


def git(*args: str) -> str:
    return subprocess.run(
        ["git", "-C", str(REPO_ROOT), *args], check=True, capture_output=True, text=True
    ).stdout


def plan(repo: str, sha: str, number: int | None, api=gh_api, run_git=git) -> dict[str, str]:
    """Decide what a run must release: nothing, with the reason, or one pull request."""
    if number is None:
        merged = [
            pull
            for pull in api(f"repos/{repo}/commits/{sha}/pulls")
            if pull.get("merged_at") and pull.get("merge_commit_sha") == sha
        ]
        if not merged:
            return skip(f"commit {sha[:7]} does not come from a pull request")
        pull = merged[0]
    else:
        pull = api(f"repos/{repo}/pulls/{number}")
        if not pull.get("merged_at"):
            return skip(f"pull request #{number} is not merged")
    number = pull["number"]
    if number in released_pull_requests(run_git("log", "--format=%B")):
        return skip(f"pull request #{number} is already released")
    commits = api(f"repos/{repo}/pulls/{number}/commits", paginate=True)
    messages = [commit["commit"]["message"] for commit in commits]
    return {
        "release": "true",
        "version": next_version(run_git("tag", "--list").splitlines(), messages),
        "pr": str(number),
        "title": " ".join(pull["title"].split()),
        "url": pull["html_url"],
        "base": pull["base"]["sha"],
        "head": pull["head"]["sha"],
    }


def skip(reason: str) -> dict[str, str]:
    return {"release": "false", "reason": reason}


# --- changelog -------------------------------------------------------------


def section(version: str, date: str, title: str, number: str, url: str, body: str) -> str:
    """Return the changelog section of a release."""
    commits = body.strip() or "- No commit listed."
    return f"## {version} — {date}\n\n{title} ([#{number}]({url}))\n\n{commits}\n"


def insert_section(changelog: str, version: str, text: str) -> str:
    """Put a release section above the earlier ones, replacing the one of the same version."""
    header, *sections = re.split(r"(?m)^(?=## )", changelog)
    kept = [part for part in sections if not part.startswith(f"## {version} ")]
    parts = [header.rstrip("\n"), text.rstrip("\n"), *(part.rstrip("\n") for part in kept)]
    return "\n\n".join(parts) + "\n"


# --- archive ---------------------------------------------------------------


def completed_changes(listing: dict) -> list[str]:
    """Return the open OpenSpec changes whose tasks are all complete."""
    return sorted(
        change["name"]
        for change in listing.get("changes", [])
        if change.get("totalTasks", 0) > 0 and change.get("completedTasks") == change["totalTasks"]
    )


def archive_completed(run=subprocess.run) -> list[str]:
    """Archive every completed change with the pinned CLI; a failure raises and stops the release."""
    openspec = str(REPO_ROOT / OPENSPEC)
    listing = run([openspec, "list", "--json"], check=True, capture_output=True, text=True, cwd=REPO_ROOT)
    names = completed_changes(json.loads(listing.stdout))
    for name in names:
        run([openspec, "archive", name, "--yes"], check=True, cwd=REPO_ROOT)
    if names:
        run([openspec, "validate", "--all", "--strict"], check=True, cwd=REPO_ROOT)
    return names


# --- command line ----------------------------------------------------------


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    planner = commands.add_parser("plan")
    planner.add_argument("--repo", required=True)
    planner.add_argument("--sha", required=True)
    planner.add_argument("--pr", type=int)
    writer = commands.add_parser("changelog")
    for option in ("version", "title", "pr", "url", "body-file", "notes-file"):
        writer.add_argument(f"--{option}", required=True)
    writer.add_argument("--date", default=datetime.now(timezone.utc).date().isoformat())
    commands.add_parser("archive")
    arguments = parser.parse_args(argv)

    if arguments.command == "plan":
        decision = plan(arguments.repo, arguments.sha, arguments.pr)
        for key, value in decision.items():
            print(f"{key}={value}")
        print(decision.get("reason") or f"release {decision['version']}", file=sys.stderr)
    elif arguments.command == "changelog":
        text = section(
            arguments.version,
            arguments.date,
            arguments.title,
            arguments.pr,
            arguments.url,
            Path(arguments.body_file).read_text(),
        )
        path = REPO_ROOT / CHANGELOG
        path.write_text(insert_section(path.read_text(), arguments.version, text))
        Path(arguments.notes_file).write_text(text)
        print(f"WRITE   {CHANGELOG} ({arguments.version})")
    else:
        for name in archive_completed():
            print(f"ARCHIVE {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

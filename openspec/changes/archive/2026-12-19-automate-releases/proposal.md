# Proposal

## Why

`main` moves from pull request to pull request with no version number, no tag and no changelog: nothing says what a given state of the repository contains, and a machine that runs `neo update` cannot tell which release it is on. Every merged pull request should become a numbered, tagged, described release, with no manual step.

## What Changes

- Every pull request merged into `main` produces a release: a commit on `main`, then an annotated tag `vX.Y.Z` on that commit.
- The version follows semantic versioning and is computed from the pull request's own commits, read one by one: the strongest conventional commit decides. The first tag is `v0.0.1`.
- `CHANGELOG.md` is created and gains one section per release, built by the Release Changelog Builder action from the commits of the pull request.
- An OpenSpec change whose tasks are all complete is archived as part of the release, so a released feature leaves no open change behind.
- The release commit holds the changelog and the archive, on top of the pull request's changes: the tag therefore contains all three.
- The key that lets the workflow write to the protected `main` branch is generated automatically, stored as an Actions secret and never displayed. It is declared, by name only, in the repository settings file.
- **BREAKING** for the protection of `main`: a deploy key with write access may now push to `main` directly. Until now every change had to go through a pull request.
- `CONTRIBUTING.md` is added and describes the whole publication flow.
- Squash stays the only merge method, with the pull request title followed by its number as the commit message. That is already the case; it becomes a stated requirement, guarded by a test, because the release relies on it.

## Capabilities

### New Capabilities

- `release-publication`: turning each pull request merged into `main` into a versioned release — version computation, changelog section, archive of completed changes, release commit and tag.
- `deploy-key-provisioning`: declaring a deploy key in the repository settings and generating it, with the Actions secret that holds its private half, whenever either is missing.

### Modified Capabilities

None. The weekly update of external assets keeps its requirements: its pull request, once merged, is released like any other.

## Impact

- **New files**: `.github/workflows/release.yml`, `.github/release-changelog.json`, `scripts/release.py` with its tests, `CHANGELOG.md`, `CONTRIBUTING.md`.
- **Repository settings as code** (`.github/repo-settings/`): a `deploy_keys` section in the settings file and its schema, deploy-key handling in `repo_settings.py`, a manual trigger on the `repo-settings` workflow.
- **Branch protection**: the ruleset of `main` gains deploy keys as a bypass actor.
- **Secrets**: a new Actions secret, `NEO_RELEASE_KEY`, written by automation only. The token behind `REPO_SETTINGS_TOKEN` needs the *Secrets* permission in addition to *Administration*: the built-in Actions token cannot write a secret.
- **History of `main`**: each merged pull request is followed by a `chore(release): vX.Y.Z` commit. A local `main` is one commit behind right after a merge.
- **Dependencies**: the Release Changelog Builder action, pinned; Node.js in the release workflow, for the pinned OpenSpec CLI.
- **Documentation**: README and `AGENTS.md` point to `CONTRIBUTING.md`; `CHANGELOG.md` joins the files never edited by hand.

## What this change does not establish

- Whether GitHub accepts a deploy key as a bypass actor on a repository owned by a personal account: the API lists the actor type, the documentation does not say it is allowed outside an organization. It is settled when the settings are first applied.
- The exact output of the Release Changelog Builder action, and that it accepts the commits of an already merged pull request as its range. Both are only observable on a real run.
- Whether a secret created by one job is visible to a later job of the same run. The workflow re-dispatches itself once to stay independent of the answer.
- The 29 pull requests merged before this change get no changelog section: the changelog starts at `v0.0.1`.

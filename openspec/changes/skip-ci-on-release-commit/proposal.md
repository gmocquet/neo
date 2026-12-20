# Proposal

## Why

The release commit only holds what the release generated: a changelog section and the archived OpenSpec changes. Pushing it still starts every workflow of the main branch — the pre-commit check, the tests, and a release run that finds nothing to release. Three runs per release that decide nothing.

## What Changes

- The message of the release commit begins with `[skip ci]`: `[skip ci] chore(release): vX.Y.Z`. GitHub then starts no workflow when that commit is pushed.
- Nothing else changes: the commit still records its pull request, and the tag is still created on it.

The release commit is no longer checked by the workflows after the fact. The archive is already validated in strict mode while the release runs, and the checks of the next pull request cover the rest.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `release-publication`: one requirement is added — the release commit starts no workflow. No existing requirement changes: a released pull request is still recognised by the number its release commit records, not by the subject of that commit.

## Impact

- `.github/workflows/release.yml`: the message of the release commit.
- `scripts/release-tests.sh`, `scripts/test_release.py`: the checks and examples follow the new message, and release commits made before this change are still recognised.
- `CONTRIBUTING.md`: the new name of the release commit.

# Proposal

## Why

Every merged pull request is now a tagged release, but a machine that installs neo has no way to say which release it runs: the update brings the commits of `main` and not its tags, and no command reads them.

## What Changes

- `neo update` also brings the release tags, so a checkout knows the releases it holds.
- A new command, `neo version`, prints the release a checkout is on, and says when the checkout holds commits made after that release.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `machine-setup`: two requirements are added — an update brings the release tags, and the release of a checkout can be read. No existing requirement changes.

## Impact

- `scripts/update.sh`: the fetch also takes the tags of the form `vX.Y.Z`.
- `Makefile`: a `version` target, reachable as `neo version` like every other target.
- `bin/neo`, README and `CONTRIBUTING.md`: the new command is listed.
- Tests: `scripts/update-tests.sh` gains the tag cases, and a `version` suite is added.

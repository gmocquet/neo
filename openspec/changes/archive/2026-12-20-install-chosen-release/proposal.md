# Proposal

## Why

A release is made in two stages: the release workflow creates the tag, then each machine comes and takes it with `neo update`. The second stage does not follow the first yet. `neo update` installs the tip of the main branch, so for the minute between a merge and its release a machine can install a commit that is not released. And there is no way to install a chosen release, or to stay on one.

## What Changes

- `neo update` brings a checkout to the latest release of the main branch instead of its latest commit. A repository without any release behaves as before.
- `neo update vX.Y.Z` installs that release and pins the checkout to it: later updates without a version leave it there.
- `neo update latest` lifts the pin and follows the releases again.
- `neo version` says when the checkout is pinned.
- A fresh install can be pinned by cloning the tag of a release.

The pin is the state of the checkout itself — detached on a release tag — and needs no configuration file. Going back to an older release only ever happens on an explicit request.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `machine-setup`: the update targets the latest release, a tag outside the main branch is never installed unasked, and the version command reports a pin. Three requirements are added: pinning a checkout to a release, lifting the pin, and refusing a version that cannot be installed.

## Impact

- `scripts/update.sh`: the target of an update, the optional version, the pinned checkout.
- `scripts/version.sh`: the pin is reported.
- `bin/neo`, `Makefile`: `neo update <version>` reaches the update as `VERSION=<version>`.
- `bootstrap.sh`: the pinned install is documented in its header.
- Tests: `scripts/update-tests.sh`, `scripts/version-tests.sh`, `bin/neo-tests.sh`.
- `README.md`, `CONTRIBUTING.md`, `AGENTS.md`: the release in two stages, the pin.
- Releases made before this change do not know how to lift a pin: from one of them, the checkout is switched back to the main branch by hand.

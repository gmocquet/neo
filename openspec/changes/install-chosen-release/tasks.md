# Tasks

## 1. The update installs releases

- [x] 1.1 Bring a checkout to the latest release of the main branch in `scripts/update.sh`, to its latest commit when there is no release, and fail when the checkout holds commits the main branch does not; verify `scripts/update-tests.sh` covers a commit not released yet, a repository without release, a tag outside the main branch and a diverged checkout
- [x] 1.2 Accept a version or `latest` in `scripts/update.sh`: pin, leave a pinned checkout where it is, lift the pin, refuse anything else; verify `scripts/update-tests.sh` covers each of them, an older release, an unknown one, a modified checkout and a clone made at a tag
- [x] 1.3 Report a pinned checkout in `scripts/version.sh`; verify `scripts/version-tests.sh` covers a pinned checkout and a detached one that is not on a release
- [x] 1.4 Pass `neo update <version>` to the update as `VERSION=<version>` in `bin/neo` and the `Makefile`; verify `bin/neo-tests.sh` covers a version, `latest` and a make variable

## 2. Documentation

- [x] 2.1 Describe the release in two stages, the update to the latest release, the pin and the pinned install in `README.md`, `CONTRIBUTING.md`, `AGENTS.md` and the header of `bootstrap.sh`; verify the commands given there are the ones the tests run

## 3. Integration

- [x] 3.1 Run every suite under bash 3.2 and under a recent bash, and the pre-commit checks; verify all pass
- [x] 3.2 Run the update from a throwaway clone of the real repository, with a throwaway home: latest, a pinned release, the version, the pin lifted, and a fresh install made at a tag; verify each ends on the expected release

## Workflow follow-up

- Run `neo update` on a real machine once this is released, and check `neo version`.

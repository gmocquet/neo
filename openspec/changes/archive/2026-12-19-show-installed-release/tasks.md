# Tasks

## 1. Release tags on a machine

- [x] 1.1 Fetch the tags of the form `vX.Y.Z` with the main branch in `scripts/update.sh`, merging the main branch alone; verify `scripts/update-tests.sh` covers a remote with releases, one without, and the fast-forward next to tags
- [x] 1.2 Add a `version` target printing the latest release of the checkout, the commits after it, or that there is no release yet; verify a new `scripts/version-tests.sh` covers the three cases on a throwaway repository
- [x] 1.3 List `neo version` in `bin/neo`, the README table of commands and `CONTRIBUTING.md`; verify `bin/neo-tests.sh` shows `neo version` running the `version` target

## 2. Integration

- [x] 2.1 Run every suite under bash 3.2 and under a recent bash, and the pre-commit checks; verify all pass

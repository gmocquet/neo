# Tasks

## 1. The marker on the release commit

- [ ] 1.1 Begin the message of the release commit with `[skip ci]` in `.github/workflows/release.yml`; verify `scripts/release-tests.sh` checks the message and still checks the order of the steps around it
- [ ] 1.2 Cover in `scripts/test_release.py` a release commit with the marker and one made before it; verify both are recognised as releases of their pull request
- [ ] 1.3 Give the new name of the release commit in `CONTRIBUTING.md`; verify no other document names the old one

## 2. Integration

- [ ] 2.1 Run every suite under bash 3.2 and under a recent bash, and the pre-commit checks; verify all pass

## Workflow follow-up

- Check, on the release of this pull request, that the release commit carries the marker, that no workflow run was started for it, and that the tag points at it.

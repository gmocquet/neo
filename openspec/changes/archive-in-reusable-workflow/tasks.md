# Tasks

## 1. A workflow of its own

- [ ] 1.1 Add `.github/workflows/workflow-openspec-archive.yml`, a reusable workflow that archives the completed changes from a given commit, names no secret, and uploads the result as a patch; verify the workflow lint passes on it
- [ ] 1.2 Call it from `.github/workflows/release.yml`, with the commit decided by the plan job, and apply its patch in the release job before the release commit; verify `scripts/release-tests.sh` checks that no secret is passed, that the release job waits for it, and that both start from the same commit
- [ ] 1.3 Describe the workflow of its own in `README.md` and `CONTRIBUTING.md`; verify the release steps listed there match the workflow

## 2. Integration

- [ ] 2.1 Run every suite under bash 3.2 and under a recent bash, and the pre-commit checks; verify all pass

## Workflow follow-up

- Check, on the release of this pull request, that the archive ran in the called workflow and that this change sits in the archive of the release commit.

# Proposal

## Why

The release archives the completed OpenSpec changes in the same job that later holds the release key. OpenSpec is third-party tooling: it should run where no credential exists at all, and the part of the release that deals with OpenSpec should be a unit of its own, called by the workflow that creates the tag.

## What Changes

- The archive of completed OpenSpec changes moves to a reusable workflow, `workflow-openspec-archive.yml`, called by the release workflow.
- That workflow receives no secret. It hands its result back as a patch, which the release applies before it creates the release commit.
- The archive and the release commit start from the same commit of the main branch, decided once when the release is planned.

What a release produces does not change: one release commit holding the changelog section and the archived changes, and one tag on it.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `release-publication`: one requirement is added — the archive runs in a workflow of its own, which receives no secret. No existing requirement changes.

## Impact

- `.github/workflows/workflow-openspec-archive.yml`: new reusable workflow.
- `.github/workflows/release.yml`: a job calls it; the release job applies its patch and no longer installs Node.
- `scripts/release-tests.sh`: checks on both workflows.
- `README.md`, `CONTRIBUTING.md`: the workflow of its own is described.
- Two official actions are added to pass the patch from one job to the next: `actions/upload-artifact` and `actions/download-artifact`.

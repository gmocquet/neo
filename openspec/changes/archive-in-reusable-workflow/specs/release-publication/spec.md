# Spec Delta

## ADDED Requirements

### Requirement: The archive runs in a workflow of its own
The archive of completed OpenSpec changes SHALL run in a reusable workflow, separate from the release workflow and called by it. That workflow SHALL receive no secret, and SHALL hand its result back to the release as a patch that the release applies before it creates the release commit. The archive and the release commit SHALL start from the same commit of the main branch.

#### Scenario: Release with a completed change
- **WHEN** a release runs while an open change has all its tasks complete
- **THEN** the called workflow archives that change, and the release commit holds the archive

#### Scenario: Nothing to archive
- **WHEN** a release runs while no open change is complete
- **THEN** the called workflow reports that nothing changed, and the release goes on without a patch

#### Scenario: No secret is passed
- **WHEN** the release calls the archive workflow
- **THEN** it passes no secret to it, and the called workflow names none

#### Scenario: Archive workflow fails
- **WHEN** the called workflow fails
- **THEN** the release job does not run, and neither a release commit nor a tag is published

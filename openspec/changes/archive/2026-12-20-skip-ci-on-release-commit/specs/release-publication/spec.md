# Spec Delta

## ADDED Requirements

### Requirement: The release commit starts no workflow
The message of the release commit SHALL begin with `[skip ci]`, followed by `chore(release):` and the version, so that pushing it to the main branch starts no workflow. A pull request SHALL still be recognised as released by the number its release commit records, whether or not that commit carries the marker.

#### Scenario: Release commit pushed
- **WHEN** the release commit of version `v0.3.2` is pushed to the main branch
- **THEN** its message begins with `[skip ci] chore(release): v0.3.2`, and no workflow run is started for it

#### Scenario: Release commit made before the marker
- **WHEN** the workflow runs for a pull request whose release commit was made without the marker
- **THEN** that pull request is still recognised as released

#### Scenario: Merged pull request
- **WHEN** a pull request is merged into the main branch
- **THEN** its own commit carries no marker, and the release workflow runs for it

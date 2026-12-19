# Spec Delta

## ADDED Requirements

### Requirement: An update brings the release tags
The update SHALL fetch, together with the main branch, the tags of the form `vX.Y.Z` that the remote holds, without changing what it merges: only the main branch is applied, as a fast-forward.

#### Scenario: Remote with releases
- **WHEN** the update runs against a remote that holds release tags
- **THEN** the checkout holds those tags afterwards

#### Scenario: Remote without release
- **WHEN** the update runs against a remote that holds no release tag
- **THEN** it completes as before

#### Scenario: Tags and the fast-forward
- **WHEN** the remote holds release tags and the checkout is behind the main branch
- **THEN** the checkout is brought to the latest commit of the main branch, and to nothing else

### Requirement: The release of a checkout can be read
A `version` command SHALL print the latest release the checkout holds. When the checkout holds commits made after that release, it SHALL also say how many. When the checkout holds no release, it SHALL say so and still succeed.

#### Scenario: Checkout exactly on a release
- **WHEN** the latest commit of the checkout is a release
- **THEN** the command prints that release, and nothing more

#### Scenario: Commits after the release
- **WHEN** the checkout holds two commits made after its latest release
- **THEN** the command prints that release followed by the number of commits after it

#### Scenario: No release yet
- **WHEN** the checkout holds no release tag
- **THEN** the command says there is no release yet and succeeds

#### Scenario: Through the neo command
- **WHEN** `neo version` runs from another directory
- **THEN** it prints the release of the repository that holds the command

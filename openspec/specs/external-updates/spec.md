# external-updates Specification

## Purpose

Keeps the vendored skills and plugins current without manual work, by looking for new upstream versions on a schedule and bringing them in through a pull request.

## Requirements

### Requirement: New versions are looked for every week and on demand
A workflow SHALL run every Thursday at 02:00 UTC and whenever it is triggered manually. It SHALL bring every external skill and plugin to its latest upstream version and regenerate the derived files.

#### Scenario: Scheduled run with a new version
- **WHEN** the scheduled run finds a newer version of an external asset
- **THEN** a pull request carrying the updated copy and the regenerated files is opened

#### Scenario: Nothing new
- **WHEN** a run finds no newer version
- **THEN** no pull request is opened

### Requirement: The pull request says what changed
The update pull request SHALL list each asset whose version or pinned revision changed, with the previous and the new value, and each asset added or removed.

#### Scenario: Version change
- **WHEN** an asset goes from one declared version to another
- **THEN** the description shows both versions for that asset

#### Scenario: Asset without a declared version
- **WHEN** an asset that declares no version moves to another commit
- **THEN** the description shows the previous and the new commit

### Requirement: The update is scanned for secrets before it is published
The workflow SHALL scan the vendored trees for secrets after the update and SHALL NOT open a pull request when the scan reports one.

#### Scenario: Secret in an updated copy
- **WHEN** the scan finds a secret in a vendored tree
- **THEN** the run fails and no pull request is opened

### Requirement: Merging depends on a dedicated token
Without the update token, the workflow SHALL open the pull request with the built-in token, start the required checks on it, and leave it for a manual merge. With the update token, the workflow SHALL open the pull request as the token's owner and merge it once the checks have passed.

#### Scenario: No token
- **WHEN** the update token is not configured
- **THEN** the pull request is opened, its checks are started by the workflow, and it stays open

#### Scenario: Token configured and checks passing
- **WHEN** the update token is configured and every check passes
- **THEN** the pull request is merged

#### Scenario: Token configured and a check failing
- **WHEN** the update token is configured and a check fails
- **THEN** the pull request is not merged and stays open

### Requirement: An automatic merge only carries external assets
The workflow SHALL commit only the vendored trees and the files generated from them, and SHALL refuse to merge a pull request that touches anything else.

#### Scenario: Unexpected file
- **WHEN** the update pull request touches a file outside the vendored trees and the generated files
- **THEN** it is left open with a warning naming the file, and is not merged

### Requirement: The update tooling never holds a token
The steps that fetch and run third-party tooling SHALL have no access to a repository token. Only the steps that publish — opening the pull request, starting checks, merging — SHALL receive one.

#### Scenario: Update step
- **WHEN** the step that updates the external assets runs
- **THEN** no repository token is present in its environment or in the checkout's stored credentials

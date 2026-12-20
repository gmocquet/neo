# external-assets Specification

## Purpose

Keeps third-party skills and plugins in the repository at an exact, known revision, and makes their version visible both in the repository and on each machine.

## Requirements

### Requirement: External assets are vendored at a pinned revision
Every external skill and plugin SHALL be committed in the repository together with a record that pins it to an exact revision: a commit, or a content digest for a source that publishes none. An install SHALL need neither the network nor the tool that fetched the asset.

#### Scenario: Skill from a git source
- **WHEN** an external skill comes from a git repository
- **THEN** its lock entry records the source and the commit it was taken at

#### Scenario: Skill from a site
- **WHEN** an external skill comes from a site that publishes archives
- **THEN** its lock entry records the source and the digest of the archive

#### Scenario: Plugin
- **WHEN** a plugin is vendored
- **THEN** its declaration records the release tag and the commit that tag resolves to

### Requirement: Versions are reported and never invented
A generated report at the root of the repository SHALL list, for every external asset, its name, type, version, source and pinned revision. The version SHALL come from the asset's own files or release tag. When an asset declares none, the report SHALL say so and identify it by its pinned commit.

#### Scenario: Asset declaring a version
- **WHEN** an external skill declares a version in its own files
- **THEN** the report shows that version

#### Scenario: Asset declaring no version
- **WHEN** an external skill declares no version anywhere
- **THEN** the report states that none is declared and links its pinned commit

#### Scenario: Plugin with per-agent manifests
- **WHEN** a plugin ships manifests whose versions differ from its release tag
- **THEN** the report shows the release version and the version of each manifest

### Requirement: Generated files and vendored copies cannot drift
A check, part of the test suites, SHALL fail when a generated file differs from what the vendored copies produce, when a vendored copy is not declared, or when a declared asset has no copy.

#### Scenario: Report edited by hand
- **WHEN** the report or a marketplace file is edited by hand
- **THEN** the check fails and names the file to regenerate

#### Scenario: New version vendored without regenerating
- **WHEN** a vendored copy changes version and the report is not regenerated
- **THEN** the check fails

#### Scenario: Undeclared copy
- **WHEN** a directory is present among the vendored copies without a lock entry or declaration
- **THEN** the check fails and names it

#### Scenario: Missing copy
- **WHEN** a lock entry or declaration has no vendored copy
- **THEN** the check fails and names it

### Requirement: Installed versions can be compared with the repository
A command SHALL show, for each external asset and each agent, whether the agent uses the repository's copy, has none, or has a copy installed by other means, and in that last case whether it differs from the repository's. An agent that is absent SHALL be shown as not installed instead.

#### Scenario: Linked from the repository
- **WHEN** an agent's skill is the link installed from the repository
- **THEN** it is shown as in order

#### Scenario: Missing
- **WHEN** an agent has no copy of an external asset
- **THEN** it is shown as missing

#### Scenario: Installed outside the repository
- **WHEN** an agent has a real copy that was not installed from the repository
- **THEN** it is shown as outside the repository, with its version, and flagged when that version cannot be shown equal to the repository's

#### Scenario: Agent not installed
- **WHEN** an agent is absent from the machine
- **THEN** every asset is shown as not installed for it, and the command still succeeds

#### Scenario: State that cannot be read
- **WHEN** an agent is present and the state of a plugin cannot be read from it
- **THEN** it is shown as not checked, and the command still succeeds

### Requirement: Vendored copies stay identical to their upstream
The repository's formatting checks SHALL skip the vendored trees, so a copy keeps matching its pinned revision. Secret scanning SHALL still cover them.

#### Scenario: Vendored file with trailing whitespace
- **WHEN** the formatting checks run on a commit that adds a vendored file an ordinary file would be rewritten for
- **THEN** the vendored file is left unchanged

#### Scenario: Secret in a vendored file
- **WHEN** a vendored file holds a secret
- **THEN** the secret scan reports it

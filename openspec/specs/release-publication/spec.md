# release-publication Specification

## Purpose

Turns every pull request merged into the main branch into a numbered, tagged and described release, so any state of the repository can be named and its content read from the changelog.

## Requirements

### Requirement: Every merged pull request is released
For each pull request merged into the main branch, the release workflow SHALL create one release commit on the main branch and one annotated tag on that commit. It SHALL also be runnable by hand, in which case it releases the pull request of the latest commit of the main branch.

#### Scenario: Pull request merged
- **WHEN** a pull request is merged into the main branch
- **THEN** a release commit is added to the main branch and a version tag points at it

#### Scenario: Manual run
- **WHEN** the workflow is started by hand and the latest pull request merged into the main branch has no release
- **THEN** that pull request is released

#### Scenario: Commit without a pull request
- **WHEN** the latest commit of the main branch does not come from a pull request
- **THEN** no release is created and the workflow ends successfully

### Requirement: The version comes from the commits of the pull request
The workflow SHALL read every commit of the pull request, one by one, and take the strongest change as the increment: a breaking change raises the major number, a feature the minor number, anything else the patch number. A commit that does not follow the conventional format SHALL count as a patch.

#### Scenario: Fixes only
- **WHEN** every commit of the pull request is a fix, a documentation or a maintenance commit
- **THEN** the patch number is raised by one

#### Scenario: One feature among other commits
- **WHEN** at least one commit of the pull request is a feature and none is breaking
- **THEN** the minor number is raised by one and the patch number returns to zero

#### Scenario: Breaking change marked in the subject
- **WHEN** a commit of the pull request carries an exclamation mark after its type
- **THEN** the major number is raised by one and the minor and patch numbers return to zero

#### Scenario: Breaking change marked in the body
- **WHEN** a commit of the pull request carries a `BREAKING CHANGE:` footer
- **THEN** the major number is raised by one

#### Scenario: Commit outside the conventional format
- **WHEN** a commit of the pull request does not follow the conventional format
- **THEN** it counts as a patch and does not fail the release

### Requirement: Versions are tags of the form vX.Y.Z
A release SHALL be tagged `vX.Y.Z`, where X, Y and Z are the major, minor and patch numbers. The next version SHALL be computed from the highest existing tag of that form; tags of any other form SHALL be ignored. When no such tag exists, the first release SHALL be `v0.0.1`, whatever the commits of the pull request.

#### Scenario: First release
- **WHEN** the repository has no version tag
- **THEN** the release is tagged `v0.0.1`, even if the pull request holds a feature or a breaking change

#### Scenario: Following release
- **WHEN** the highest version tag is `v0.3.1` and the pull request holds a feature
- **THEN** the release is tagged `v0.4.0`

#### Scenario: Unrelated tag
- **WHEN** the repository holds a tag that is not of the form `vX.Y.Z`
- **THEN** it has no effect on the next version

### Requirement: The version is computed before anything is written
The workflow SHALL determine the next version before it changes any file, and SHALL create the tag only once the release commit exists.

#### Scenario: Order of a release
- **WHEN** a release runs
- **THEN** the version is known first, the changelog and the archive are written next, the release commit follows, and the tag comes last

### Requirement: The changelog gains one section per release
`CHANGELOG.md` SHALL gain, above the earlier ones, one section per release giving the version, the date, the title and number of the pull request, and the commits of the pull request grouped by type. The grouped list SHALL be built by the Release Changelog Builder action from the commits of the pull request.

#### Scenario: New release
- **WHEN** a release is prepared
- **THEN** its section is inserted above the section of the previous release, and the earlier sections are unchanged

#### Scenario: Same release prepared twice
- **WHEN** the section of a version is written a second time
- **THEN** the changelog holds a single section for that version

### Requirement: Completed OpenSpec changes are archived with the release
The release commit SHALL archive every open OpenSpec change whose tasks are all complete, and fold its spec deltas into the specs. A change with a task left to do SHALL stay open. A failed archive SHALL stop the release before anything is published.

#### Scenario: Change with every task complete
- **WHEN** a release runs while an open change has all its tasks complete
- **THEN** the release commit moves that change to the archive and updates the specs

#### Scenario: Change in progress
- **WHEN** a release runs while an open change has a task left to do
- **THEN** that change is left open

#### Scenario: Archive fails
- **WHEN** archiving a completed change fails
- **THEN** the release fails, and neither a release commit nor a tag is published

### Requirement: The tag contains the pull request, the changelog and the archive
The release commit SHALL hold the changelog section and the archived changes on top of the changes of the pull request, and the tag SHALL point at it. The commit and the tag SHALL be published together or not at all; when the main branch moved in the meantime, the release SHALL be attempted again for the same pull request.

#### Scenario: Content of a tag
- **WHEN** a version tag is checked out
- **THEN** the tree holds the changes of the pull request, the changelog section of that version and the archived changes

#### Scenario: Main branch moved during the release
- **WHEN** another commit reached the main branch before the release commit was published
- **THEN** neither the commit nor the tag is published, and a new attempt computes the version again for the same pull request

### Requirement: A pull request is released once
The workflow SHALL NOT release a pull request that already has a release, and a release commit SHALL NOT itself be released. Each release commit SHALL record the number of the pull request it releases.

#### Scenario: Release commit reaches the main branch
- **WHEN** the release commit is pushed to the main branch
- **THEN** no further release is created for it

#### Scenario: Workflow run again for a released pull request
- **WHEN** the workflow runs for a pull request whose number is recorded in an existing release commit
- **THEN** it ends successfully without creating anything

### Requirement: Pull requests are merged by squash under their title
The repository SHALL accept squash as its only merge method, and the squash commit message SHALL be the title of the pull request followed by its number in parentheses, with an empty body. The release relies on it to find the pull request of a commit.

#### Scenario: Declared merge settings
- **WHEN** the test suite reads the repository settings file
- **THEN** it fails unless squash is the only merge method allowed, the commit title is the pull request title and the commit body is blank

### Requirement: Third-party steps never hold the release credential
The steps of the release that run third-party tooling SHALL have access neither to the release key nor to the administration token. Only the step that provisions the key and the step that publishes SHALL receive a credential.

#### Scenario: Changelog and archive steps
- **WHEN** the step that builds the changelog or the step that archives a change runs
- **THEN** neither the release key nor the administration token is present in its environment or on disk

### Requirement: A release without its key waits for it
When the secret holding the release key is missing, the workflow SHALL have the key provisioned and then run again. When provisioning is not possible, it SHALL stop with a message naming what is missing, and SHALL NOT publish anything.

#### Scenario: Key missing and provisioning possible
- **WHEN** a release starts and the secret holding the release key does not exist
- **THEN** the key is provisioned and the release runs again for the same pull request

#### Scenario: Key missing and provisioning impossible
- **WHEN** a release starts, the secret does not exist and the administration token cannot create it
- **THEN** the workflow stops with a message naming the missing permission, and nothing is published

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

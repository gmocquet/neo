# machine-setup Specification

## Purpose

Puts the whole stack on a new computer or a cloud session with one command, and keeps a machine current on demand without ever disturbing work in progress.

## Requirements

### Requirement: One command installs everything
A bootstrap command SHALL check that the required tools are present, install the pinned secret scanner when it is missing, then install skills, hooks, plugins and the `neo` command. It SHALL stop before installing anything when a required tool is missing or the scanner cannot be installed.

#### Scenario: Every tool present
- **WHEN** the bootstrap runs on a machine that has the required tools and the scanner
- **THEN** everything is installed

#### Scenario: Required tool missing
- **WHEN** a required tool is missing
- **THEN** the bootstrap fails, names the tool, and installs nothing

#### Scenario: Scanner cannot be installed
- **WHEN** the scanner is missing and its download fails
- **THEN** the bootstrap fails and installs nothing

### Requirement: The secret scanner is installed from a verified release
The scanner installer SHALL install one pinned release and SHALL verify the downloaded archive against a checksum recorded in the repository before installing it. It SHALL do nothing when a scanner is already present, and SHALL refuse a platform for which no checksum is recorded.

#### Scenario: Checksum mismatch
- **WHEN** the downloaded archive does not match the recorded checksum
- **THEN** the installer fails and installs nothing

#### Scenario: Scanner already present
- **WHEN** a scanner is already on the path
- **THEN** nothing is downloaded or installed

#### Scenario: Unsupported platform
- **WHEN** the platform has no recorded checksum
- **THEN** the installer fails before downloading anything

### Requirement: An update pulls the main branch and reinstalls
The update SHALL fetch the main branch over an anonymous connection, apply it as a fast-forward, then install everything again, whether or not anything was pulled.

#### Scenario: Checkout behind
- **WHEN** the checkout is behind the main branch
- **THEN** it is brought to the latest commit and everything is installed again

#### Scenario: Checkout current
- **WHEN** the checkout is already at the latest commit
- **THEN** it says so and everything is installed again

#### Scenario: The update script itself changes
- **WHEN** the pulled commits replace the update script
- **THEN** the running update completes normally

### Requirement: An update never disturbs local work
The update SHALL leave the checkout exactly as it is, pulling nothing and installing nothing, when it is on another branch or carries changes to tracked files. It SHALL fail, without merging, when the checkout diverged from the main branch. Untracked files SHALL NOT prevent an update.

#### Scenario: Other branch
- **WHEN** the checkout is on a branch other than main
- **THEN** nothing is pulled, nothing is installed, and the command succeeds with a notice

#### Scenario: Local changes
- **WHEN** a tracked file has uncommitted changes
- **THEN** nothing is pulled, nothing is installed, and the changes are intact

#### Scenario: Diverged history
- **WHEN** the checkout holds commits that the main branch does not
- **THEN** the update fails, the checkout is not merged, and nothing is installed

#### Scenario: Untracked files
- **WHEN** the checkout only holds untracked files
- **THEN** the update proceeds

### Requirement: A neo command drives the install from anywhere
A `neo` command SHALL run the repository's commands from any directory, finding the repository from its own location through symbolic links. It SHALL offer `update`, `sync`, `unsync` and `versions`, list the available commands when given none, and pass extra arguments through.

#### Scenario: Called through its link
- **WHEN** `neo` is reached through a chain of symbolic links from another directory
- **THEN** it acts on the repository that holds it

#### Scenario: Update
- **WHEN** `neo update` runs
- **THEN** the repository's update runs

#### Scenario: No argument
- **WHEN** `neo` runs without argument
- **THEN** the available commands are listed

### Requirement: The neo command is linked without overwriting anything
The install SHALL link `neo` into a directory of the user's path when that directory exists, and SHALL never create that directory nor overwrite a `neo` it did not install. The uninstall SHALL remove only its own link.

#### Scenario: Directory missing
- **WHEN** the target directory does not exist
- **THEN** it is not created and the install continues

#### Scenario: Foreign command of the same name
- **WHEN** the target directory holds a `neo` installed by something else
- **THEN** it is kept as it is and reported

### Requirement: Install and uninstall cover the whole stack
One command SHALL install skills, hooks, plugins and the `neo` command together, and one command SHALL remove exactly what the first installed.

#### Scenario: Install then uninstall
- **WHEN** everything is installed in an empty home directory and then uninstalled
- **THEN** no skill link, plugin or command link is left, and the hook files hold no entry of the repository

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

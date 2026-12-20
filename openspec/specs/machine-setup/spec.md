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
The update SHALL fetch the main branch over an anonymous connection and bring the checkout, as a fast-forward, to the latest release that branch holds, or to its latest commit when it holds no release. It SHALL then install everything again, whether or not anything was pulled.

#### Scenario: Checkout behind
- **WHEN** the checkout is behind the latest release of the main branch
- **THEN** it is brought to that release and everything is installed again

#### Scenario: Checkout current
- **WHEN** the checkout is already at the latest release
- **THEN** it says so and everything is installed again

#### Scenario: Commit not released yet
- **WHEN** the main branch holds a commit made after its latest release
- **THEN** the checkout is brought to the latest release, and that commit is not installed

#### Scenario: Repository without release
- **WHEN** the main branch holds no release
- **THEN** the checkout is brought to the latest commit of the main branch

#### Scenario: The update script itself changes
- **WHEN** the pulled commits replace the update script
- **THEN** the running update completes normally

### Requirement: An update never disturbs local work
The update SHALL leave the checkout exactly as it is, pulling nothing and installing nothing, when it is on another branch, on a detached commit that is not a release, or carries changes to tracked files. It SHALL fail, without merging, when the checkout holds commits that the main branch does not. Untracked files SHALL NOT prevent an update. An update asked for a version SHALL fail, instead of succeeding with a notice, when it leaves the checkout as it is.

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

#### Scenario: Version asked on a modified checkout
- **WHEN** an update is asked for a version while a tracked file has uncommitted changes
- **THEN** the update fails, the changes are intact, and nothing is installed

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
The update SHALL fetch, together with the main branch, the tags of the form `vX.Y.Z` that the remote holds. An update that is not asked for a version SHALL never install a tag that is not on the main branch.

#### Scenario: Remote with releases
- **WHEN** the update runs against a remote that holds release tags
- **THEN** the checkout holds those tags afterwards

#### Scenario: Remote without release
- **WHEN** the update runs against a remote that holds no release tag
- **THEN** it completes as before

#### Scenario: Tags and the fast-forward
- **WHEN** the remote holds release tags and the checkout is behind the main branch
- **THEN** the checkout is brought to the latest release of the main branch, as a fast-forward

#### Scenario: Tag outside the main branch
- **WHEN** the remote holds a release tag on a branch other than main, higher than every release of the main branch
- **THEN** the checkout is brought to the latest release of the main branch, and to nothing else

### Requirement: The release of a checkout can be read
A `version` command SHALL print the latest release the checkout holds. When the checkout holds commits made after that release, it SHALL also say how many. When the checkout is pinned to that release, it SHALL say so. When the checkout holds no release, it SHALL say so and still succeed.

#### Scenario: Checkout exactly on a release
- **WHEN** the latest commit of the checkout is a release and the checkout is on the main branch
- **THEN** the command prints that release, and nothing more

#### Scenario: Commits after the release
- **WHEN** the checkout holds two commits made after its latest release
- **THEN** the command prints that release followed by the number of commits after it

#### Scenario: Pinned checkout
- **WHEN** the checkout is pinned to a release
- **THEN** the command prints that release followed by the word pinned

#### Scenario: No release yet
- **WHEN** the checkout holds no release tag
- **THEN** the command says there is no release yet and succeeds

#### Scenario: Through the neo command
- **WHEN** `neo version` runs from another directory
- **THEN** it prints the release of the repository that holds the command

### Requirement: A checkout can be pinned to a release
An update asked for a version of the form `vX.Y.Z` SHALL bring the checkout to that release, detached from any branch, and install everything again. A checkout detached on a release tag is pinned: an update that is not asked for a version SHALL leave it on that release and still install everything again. Going back to an older release SHALL only happen when that version is asked for.

#### Scenario: Pin a release
- **WHEN** an update is asked for a version that exists
- **THEN** the checkout is detached on that release and everything is installed again

#### Scenario: Older release
- **WHEN** an update is asked for a version older than the one the checkout is on
- **THEN** the checkout goes back to that release

#### Scenario: Pinned checkout updated
- **WHEN** an update without a version runs on a pinned checkout while newer releases exist
- **THEN** the checkout stays on its release, everything is installed again, and the way to lift the pin is given

#### Scenario: Through the neo command
- **WHEN** `neo update v0.3.1` runs
- **THEN** the update receives that version

### Requirement: A pin is lifted on request
An update asked for `latest` SHALL lift the pin: it SHALL put the checkout back on the main branch, creating that branch when the checkout does not hold it, and bring it to the latest release.

#### Scenario: Pin lifted
- **WHEN** an update asked for `latest` runs on a pinned checkout
- **THEN** the checkout is back on the main branch, at the latest release

#### Scenario: Fresh install of a release
- **WHEN** the repository was cloned at the tag of a release, without the main branch
- **THEN** the checkout is pinned to that release, and an update asked for `latest` puts it on the main branch at the latest release

#### Scenario: Through the neo command
- **WHEN** `neo update latest` runs
- **THEN** the update receives `latest`

### Requirement: An update refuses a version it cannot install
An update asked for something that is neither `latest` nor of the form `vX.Y.Z`, or for a version that does not exist, SHALL fail, leave the checkout unchanged and install nothing.

#### Scenario: Unknown version
- **WHEN** an update is asked for a version that does not exist
- **THEN** it fails, the checkout is unchanged, and nothing is installed

#### Scenario: Invalid argument
- **WHEN** an update is asked for something that is neither `latest` nor of the form `vX.Y.Z`
- **THEN** it fails, the checkout is unchanged, and nothing is installed

### Requirement: The agents to serve can be given on the command line
`neo update`, `neo sync` and the bootstrap command SHALL accept one `--agent` option per agent to serve, and SHALL then install for exactly those agents. They SHALL refuse a name that is not an agent, and the bootstrap SHALL refuse any other argument, before updating or installing anything.

#### Scenario: Update with agents
- **WHEN** `neo update --agent claude --agent cursor` runs
- **THEN** the update installs for Claude Code and Cursor, and for no other agent

#### Scenario: Version and agents together
- **WHEN** `neo update v0.3.1 --agent claude` runs
- **THEN** the update receives that version and installs for Claude Code alone

#### Scenario: Bootstrap of a machine where no agent has run
- **WHEN** the bootstrap runs with `--agent claude --agent codex` on a machine that holds neither their directory nor their program
- **THEN** everything is installed for Claude Code and Codex

#### Scenario: Unknown agent
- **WHEN** a command is given `--agent` with a name that is not an agent
- **THEN** it fails, names it, and nothing is updated or installed

#### Scenario: Option without a name
- **WHEN** a command is given `--agent` as its last argument
- **THEN** it fails, and nothing is updated or installed

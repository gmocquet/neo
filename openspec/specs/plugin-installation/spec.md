# plugin-installation Specification

## Purpose

Lets one declaration of plugins serve Claude Code, Codex and Cursor, each through its own plugin mechanism, without touching a plugin the user installed by other means.

## Requirements

### Requirement: Plugins are declared once
A single declaration SHALL list every plugin, the release it is pinned at and the agents it targets. The marketplace file each agent reads SHALL be generated from that declaration, and a plugin SHALL appear only in the marketplace of the agents it targets.

#### Scenario: Plugin for the three agents
- **WHEN** a plugin targets the three agents and the files are generated
- **THEN** it appears in the marketplace file of each agent, in that agent's format, pointing at the vendored copy

#### Scenario: Plugin for one agent
- **WHEN** a plugin targets a single agent
- **THEN** it appears in that agent's marketplace file and in no other

### Requirement: Plugins are installed for the agents present
The install SHALL register the repository as a marketplace and install each plugin through the plugin commands of Claude Code and of Codex, and SHALL copy each plugin into Cursor's local plugins directory. An agent that is absent SHALL be skipped without failing. The plugin commands of an agent SHALL be run with the program found for it, wherever it is installed.

#### Scenario: Claude Code and Codex
- **WHEN** the install runs on a machine where both are present and their programs are found
- **THEN** the repository is added as a marketplace of each and every plugin targeting that agent is installed from it

#### Scenario: Codex embedded in its desktop application
- **WHEN** the install runs on a machine where the `codex` program is found only inside its desktop application
- **THEN** the plugins targeting Codex are installed with that program

#### Scenario: Cursor
- **WHEN** the install runs on a machine that has Cursor
- **THEN** each plugin targeting Cursor is copied into its local plugins directory

#### Scenario: Agent absent
- **WHEN** an agent is not installed on the machine
- **THEN** it is reported as skipped, nothing is created for it, and the install succeeds

#### Scenario: Agent present without a program
- **WHEN** Claude Code or Codex is present and no program is found to drive it
- **THEN** its plugins are reported as not installed, and the install succeeds

### Requirement: A failing agent command stops the install
The install SHALL stop with a failure, showing the agent's own output, when a plugin command of an agent fails.

#### Scenario: Marketplace registration fails
- **WHEN** an agent's command to add the marketplace fails
- **THEN** the install fails and shows that command's output

### Requirement: A copied plugin is marked and a foreign one is never overwritten
A plugin copied for Cursor SHALL carry a marker recording the commit it was copied at. The install SHALL refresh a copy that carries the marker and SHALL leave untouched, and report, a plugin directory that does not.

#### Scenario: Refresh of its own copy
- **WHEN** the install runs again after the vendored plugin changed
- **THEN** the copy matches the vendored plugin exactly, files that disappeared upstream included

#### Scenario: Plugin installed by other means
- **WHEN** Cursor's local plugins directory already holds a plugin of the same name without the marker
- **THEN** it is kept as it is and reported

### Requirement: Uninstall removes only what was installed
The uninstall SHALL remove each plugin and the marketplace through the agents' commands and SHALL delete only the Cursor copies that carry the marker. It SHALL succeed when nothing is installed.

#### Scenario: Copy with the marker
- **WHEN** the uninstall runs
- **THEN** the Cursor copy carrying the marker is deleted and a copy without it is kept

#### Scenario: Nothing installed
- **WHEN** the uninstall runs and no plugin is installed
- **THEN** it succeeds

### Requirement: An unsafe plugin name is refused
Install, uninstall and update SHALL refuse, before doing anything, a declaration holding a plugin name that could designate a path outside the plugins directories.

#### Scenario: Name with a parent-directory segment
- **WHEN** the declaration holds a plugin named with a path separator or a parent-directory segment
- **THEN** the command fails, no agent command is run, and no directory is copied or deleted

### Requirement: A plugin update takes the newest stable release
The update SHALL replace the vendored copy of each plugin with the upstream tree of the newest stable release of its tag series, at the commit that tag resolves to, and SHALL record the new tag and commit. Pre-releases and other tag series SHALL be ignored.

#### Scenario: Newer stable release
- **WHEN** upstream published a newer stable release
- **THEN** the vendored copy becomes that release's tree, without leftovers of the previous one, and the declaration records its tag and commit

#### Scenario: Only a pre-release is newer
- **WHEN** the only newer tags are pre-releases or belong to another series
- **THEN** the plugin is left unchanged

#### Scenario: Already current
- **WHEN** the vendored copy is already at the newest stable release
- **THEN** nothing changes

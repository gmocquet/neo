# Spec Delta

## MODIFIED Requirements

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

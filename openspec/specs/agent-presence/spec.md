# agent-presence Specification

## Purpose

Decides once, the same way for every installer and report, which coding agents a machine has, so that nothing is created for an agent that is not there and nothing is withheld from one that is.

## Requirements

### Requirement: An agent is present by its directory or its program
An agent SHALL be considered present when its configuration directory exists or when the program that drives it is found. The program of Codex SHALL be looked for on the path, then inside the desktop application that embeds it, whose location SHALL be overridable through an environment variable.

#### Scenario: Configuration directory
- **WHEN** the configuration directory of an agent exists
- **THEN** the agent is present

#### Scenario: Program on the path
- **WHEN** an agent has no configuration directory and its program is on the path
- **THEN** the agent is present

#### Scenario: Codex embedded in its desktop application
- **WHEN** the `codex` program is not on the path and the desktop application holds one
- **THEN** Codex is present, and that program is the one used to drive it

#### Scenario: Neither directory nor program
- **WHEN** an agent has neither a configuration directory nor a program
- **THEN** the agent is absent

### Requirement: A given list of agents replaces the detection
When the `NEO_AGENTS` environment variable names agents, exactly those agents SHALL be present, whatever the machine holds. A name that is not an agent SHALL be refused before anything is written.

#### Scenario: Agent named on a machine that lacks it
- **WHEN** the list names an agent that has neither directory nor program
- **THEN** the agent is present

#### Scenario: Agent left out of the list
- **WHEN** the list leaves out an agent whose configuration directory exists
- **THEN** the agent is absent

#### Scenario: Unknown name
- **WHEN** the list holds a name that is not an agent
- **THEN** the command fails, names it, and nothing is written

### Requirement: Removal does not depend on presence
An uninstall SHALL cover the three agents whether or not they are present. An install SHALL remove nothing that an earlier install left for an agent that is now absent.

#### Scenario: Uninstall after an agent is gone
- **WHEN** the uninstall runs and an agent that was served is no longer present
- **THEN** the hooks and the skill links installed for it are removed

#### Scenario: Install after an agent is gone
- **WHEN** the install runs and an agent that an earlier install served is now absent
- **THEN** what was installed for it is left as it is

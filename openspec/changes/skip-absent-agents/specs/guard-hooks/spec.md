# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: Hooks are registered for the three agents`
- TO: `### Requirement: Hooks are registered for the agents present`

## MODIFIED Requirements

### Requirement: Hooks are registered for the agents present
The registration SHALL add every hook of the repository to the user-level configuration of each agent that is present among Claude Code, Codex and Cursor, in the layout each agent reads, targeting the name each agent gives its shell tool. An agent that is absent SHALL be skipped, and nothing SHALL be created for it. Each configuration file SHALL be overridable through an environment variable.

#### Scenario: Claude Code and Codex
- **WHEN** the registration runs on a machine where both are present
- **THEN** each hook appears in the Claude Code settings and in the Codex hooks file, grouped under the shell tool matcher

#### Scenario: Cursor
- **WHEN** the registration runs on a machine where Cursor is present
- **THEN** each hook appears in the Cursor hooks file as a flat entry targeting Cursor's shell tool, with its timeout

#### Scenario: Missing file
- **WHEN** the configuration file of an agent that is present does not exist
- **THEN** it is created holding only the repository's hooks

#### Scenario: Agent absent
- **WHEN** the registration runs and an agent is absent
- **THEN** that agent is reported as skipped, and neither its configuration file nor its directory is created

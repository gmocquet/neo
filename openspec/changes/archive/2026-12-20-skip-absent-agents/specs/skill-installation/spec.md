# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: Skills reach the three agents`
- TO: `### Requirement: Skills reach the agents present`

## MODIFIED Requirements

### Requirement: Skills reach the agents present
The installer SHALL install into the skill directory of Claude Code when Claude Code is present, and into the skill directory shared by Codex and Cursor when either of them is present. A directory none of whose agents is present SHALL be skipped and SHALL NOT be created. Each target directory SHALL be overridable through an environment variable.

#### Scenario: Default targets
- **WHEN** the install runs with no override on a machine where the three agents are present
- **THEN** the same set of skills is linked in `~/.claude/skills` and in `~/.agents/skills`

#### Scenario: Overridden targets
- **WHEN** the install runs with both target variables set
- **THEN** the skills are linked in those directories and the default ones are not touched

#### Scenario: Neither Codex nor Cursor
- **WHEN** the install runs on a machine where Claude Code is present and neither Codex nor Cursor is
- **THEN** the skills are linked for Claude Code, and the shared directory is reported as skipped and not created

#### Scenario: One of Codex and Cursor
- **WHEN** the install runs on a machine where only one of Codex and Cursor is present
- **THEN** the skills are linked in the shared directory

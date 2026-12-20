# Spec Delta

## ADDED Requirements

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

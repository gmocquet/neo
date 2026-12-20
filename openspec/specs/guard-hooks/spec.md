# guard-hooks Specification

## Purpose

Enforces the repository's guardrails on shell commands whichever agent issues them: no secret in a commit, no AI attribution in a commit or a pull request.

## Requirements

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

### Requirement: Existing configuration is preserved
Registration and removal SHALL only add or remove entries whose command points into the repository. Every other key, hook and entry SHALL be left as it is.

#### Scenario: Foreign hooks on the same event
- **WHEN** a configuration already holds hooks from another source on the same event
- **THEN** they are still present, unchanged, after registration and after removal

#### Scenario: Invalid configuration file
- **WHEN** a configuration file is not valid JSON
- **THEN** the registration fails and the file is left byte for byte as it was

### Requirement: Registration and removal are idempotent
Registering twice SHALL leave a single entry per hook. Removing twice SHALL succeed, and removal SHALL never create a configuration file.

#### Scenario: Registered twice
- **WHEN** the registration runs twice
- **THEN** each hook appears once per agent

#### Scenario: Removal with nothing installed
- **WHEN** the removal runs and a configuration file does not exist
- **THEN** it succeeds and that file is not created

### Requirement: A commit carrying a secret is blocked
The secret guard SHALL block a commit command when the secret scanner finds a secret in the staged changes, and SHALL block every commit command when the scanner is not installed. It SHALL let any other command through.

#### Scenario: Staged secret
- **WHEN** an agent issues a commit command while a secret is staged
- **THEN** the command is blocked and the agent is told why

#### Scenario: Scanner missing
- **WHEN** an agent issues a commit command and the scanner is not installed
- **THEN** the command is blocked

#### Scenario: Clean commit
- **WHEN** an agent issues a commit command with nothing secret staged
- **THEN** the command is allowed

### Requirement: An AI attribution is blocked
The attribution guard SHALL block a commit command or a pull-request create or edit command whose text carries an AI attribution. A plain mention of an AI product SHALL NOT be treated as an attribution.

#### Scenario: Attribution trailer
- **WHEN** an agent issues a commit command whose message carries a co-author trailer naming an AI
- **THEN** the command is blocked and the matched phrasing is reported

#### Scenario: Plain mention
- **WHEN** an agent issues a commit command whose message merely mentions an AI product
- **THEN** the command is allowed

### Requirement: Each agent gets the verdict in its own form
A guard SHALL give Claude Code and Codex its verdict through the exit code, printing nothing on standard output when it allows. It SHALL give Cursor a JSON verdict on standard output, and additionally exit with the blocking code when it denies.

#### Scenario: Allow under Claude Code or Codex
- **WHEN** a guard allows a command issued through the tool named `Bash`
- **THEN** it exits successfully and prints nothing on standard output

#### Scenario: Allow under Cursor
- **WHEN** a guard allows a command issued through the tool named `Shell`
- **THEN** it prints a JSON allow verdict and exits successfully

#### Scenario: Deny under Cursor
- **WHEN** a guard blocks a command issued through the tool named `Shell`
- **THEN** it prints a JSON deny verdict carrying the reason and exits with the blocking code

### Requirement: Other tools are ignored
A guard SHALL allow, without output, a call to any tool that is not a shell tool.

#### Scenario: File-reading tool
- **WHEN** a guard receives a call to a tool that is neither `Bash` nor `Shell`
- **THEN** it exits successfully without output, whatever the call contains

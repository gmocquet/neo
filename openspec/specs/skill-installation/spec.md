# skill-installation Specification

## Purpose

Makes every skill of the repository, own or external, available to Claude Code, Codex and Cursor at the user level, without ever damaging what the user installed by other means.

## Requirements

### Requirement: Own and external skills are installed together
The installer SHALL install every skill found in the own set and in the external set, as one union, each as a symbolic link to its copy in the repository. A directory is a skill when it holds a `SKILL.md`.

#### Scenario: Both sets are installed
- **WHEN** the install runs on a repository holding own skills and external skills
- **THEN** each of them is linked in the agent skill directories, pointing at its copy in the repository

#### Scenario: A directory without a skill file is ignored
- **WHEN** a directory of a skill set holds no `SKILL.md`
- **THEN** it is not installed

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

### Requirement: Installation is idempotent
Running the install again SHALL leave exactly one valid link per skill.

#### Scenario: Second run
- **WHEN** the install runs twice in a row
- **THEN** the target directories hold the same links as after the first run

### Requirement: Foreign entries are never overwritten
The installer SHALL leave untouched, and report, any real file or directory and any live symbolic link that it did not install, even when it bears the name of a skill to install. A symbolic link whose target no longer exists MAY be replaced.

#### Scenario: A real directory bears the name of a skill
- **WHEN** a target directory already holds a real directory named like a skill
- **THEN** that directory is kept as it is, it is reported, and the other skills are still installed

#### Scenario: A live foreign link bears the name of a skill
- **WHEN** a target directory holds a symbolic link, installed by something else, whose target exists
- **THEN** that link is kept as it is and reported

#### Scenario: A dangling link bears the name of a skill
- **WHEN** a target directory holds a symbolic link whose target no longer exists
- **THEN** it is replaced by the link to the repository copy

### Requirement: A name present in both sets stops the install
The installer SHALL fail, before writing anything, when the same skill name exists in the own set and in the external set.

#### Scenario: Duplicate name
- **WHEN** a skill name exists in both sets
- **THEN** the install fails, names the duplicate, and no target directory is created or changed

### Requirement: Skills that left the repository are pruned
The installer SHALL remove, at the next install, the link of a skill that is no longer in the repository, and SHALL re-point the link of a skill that moved inside it.

#### Scenario: A skill was removed
- **WHEN** a skill is deleted from the repository and the install runs again
- **THEN** its link is removed from every target directory

#### Scenario: A skill moved to another set
- **WHEN** a link installed from an earlier layout points at a path that no longer exists in the repository
- **THEN** the install re-points it to the skill's current location, without leaving a duplicate

### Requirement: Uninstall removes only what was installed
The uninstall SHALL remove the links pointing into the repository's skill sets and nothing else, and SHALL be safe to run again.

#### Scenario: Mixed directory
- **WHEN** a target directory holds links installed from the repository next to a real directory and a foreign link
- **THEN** only the links installed from the repository are removed

### Requirement: A skill is named after its directory
Every skill of the repository SHALL declare a name equal to the name of its directory, so that agents requiring this equality can load it.

#### Scenario: Name check
- **WHEN** the test suite inspects the skills of the repository
- **THEN** it fails if one declares a name different from its directory, or if two skills share a name

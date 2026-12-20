# Spec Delta

## MODIFIED Requirements

### Requirement: Installed versions can be compared with the repository
A command SHALL show, for each external asset and each agent, whether the agent uses the repository's copy, has none, or has a copy installed by other means, and in that last case whether it differs from the repository's. An agent that is absent SHALL be shown as not installed instead.

#### Scenario: Linked from the repository
- **WHEN** an agent's skill is the link installed from the repository
- **THEN** it is shown as in order

#### Scenario: Missing
- **WHEN** an agent has no copy of an external asset
- **THEN** it is shown as missing

#### Scenario: Installed outside the repository
- **WHEN** an agent has a real copy that was not installed from the repository
- **THEN** it is shown as outside the repository, with its version, and flagged when that version cannot be shown equal to the repository's

#### Scenario: Agent not installed
- **WHEN** an agent is absent from the machine
- **THEN** every asset is shown as not installed for it, and the command still succeeds

#### Scenario: State that cannot be read
- **WHEN** an agent is present and the state of a plugin cannot be read from it
- **THEN** it is shown as not checked, and the command still succeeds

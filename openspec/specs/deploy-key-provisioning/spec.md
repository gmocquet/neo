# deploy-key-provisioning Specification

## Purpose

Gives an automation of this public repository a deploy key without anyone creating, seeing or storing it by hand: the key is declared by name and generated when it is missing.

## Requirements

### Requirement: A deploy key is declared by name only
The repository settings file SHALL declare each managed deploy key by its title, its access level and the name of the Actions secret that holds its private half. The file SHALL NOT be able to hold key material: its schema SHALL reject any other field.

#### Scenario: Valid declaration
- **WHEN** the settings file declares a deploy key with a title, an access level and a secret name
- **THEN** it passes validation

#### Scenario: Key material in the file
- **WHEN** a deploy key declaration carries a field holding a key
- **THEN** validation fails

#### Scenario: Reserved secret name
- **WHEN** a declaration names a secret that GitHub would refuse, such as one starting with `GITHUB_`
- **THEN** validation fails

### Requirement: A missing key or secret is generated
Applying the settings SHALL, for each declared deploy key, generate a new key pair when the deploy key or its secret is missing, register the public half as a deploy key with the declared access level, and store the private half in the declared secret. When both exist, it SHALL change nothing.

#### Scenario: Neither exists
- **WHEN** the settings are applied and neither the deploy key nor the secret exists
- **THEN** a deploy key with the declared title is registered and the secret is created

#### Scenario: Both exist
- **WHEN** the settings are applied and both the deploy key and the secret exist
- **THEN** neither is changed and no key is generated

#### Scenario: Applied twice
- **WHEN** the settings are applied twice in a row
- **THEN** the second run generates nothing

### Requirement: Deleting either half renews the key
When only one of the deploy key and its secret exists, applying the settings SHALL generate a new pair, replace the remaining half, and leave no deploy key registered under the declared title other than the new one.

#### Scenario: Secret deleted
- **WHEN** the secret was deleted and the deploy key still exists
- **THEN** the old deploy key is removed, a new one is registered, and the secret is created again

#### Scenario: Deploy key deleted
- **WHEN** the deploy key was deleted and the secret still exists
- **THEN** a new deploy key is registered and the secret is overwritten with the matching private half

### Requirement: The private key is never exposed
The private half of a generated key SHALL go straight into the Actions secret. It SHALL NOT appear in any output, log, command argument or file of the repository, and the temporary files used to generate it SHALL be removed, including when the operation fails.

#### Scenario: Output of a generation
- **WHEN** a key is generated and stored
- **THEN** nothing printed by the command contains any part of the private key

#### Scenario: Temporary files
- **WHEN** a generation ends, successfully or not
- **THEN** no file holding the private key remains

#### Scenario: Passing the key to the secret store
- **WHEN** the private key is handed to the command that stores the secret
- **THEN** it is passed on standard input, never as an argument

### Requirement: Drift is reported without revealing anything
The comparison between the settings file and the live repository SHALL report, by title and secret name, a declared deploy key or secret that is missing. Exporting the live repository SHALL record each declared deploy key with its title, access level and secret name, SHALL only name the deploy keys that are not declared, and SHALL record no key material.

#### Scenario: Secret missing
- **WHEN** the comparison runs and a declared secret does not exist
- **THEN** the report names that secret as missing

#### Scenario: Export of a declared key
- **WHEN** the live repository is exported to the settings file
- **THEN** each declared deploy key is recorded with its title, access level and secret name, and nothing else

#### Scenario: Export with a key that is not declared
- **WHEN** the live repository holds a deploy key that the settings file does not declare
- **THEN** that key is named on output and left out of the file

### Requirement: A token that cannot store a secret is reported before anything changes
When the token in use cannot write Actions secrets, applying the settings SHALL fail with a message naming the missing permission, and SHALL NOT leave a deploy key registered without its secret.

#### Scenario: Permission missing
- **WHEN** the settings are applied with a token that cannot write secrets and a key must be generated
- **THEN** the command fails, names the missing permission, and no new deploy key remains registered

### Requirement: Keys are only provisioned from trusted runs
The workflow that provisions a key SHALL only run for the main branch or when started by hand, never for a pull request, and SHALL apply the settings one run at a time.

#### Scenario: Pull request
- **WHEN** a pull request is opened or updated, including from a fork
- **THEN** no key is provisioned and no secret is made available to it

#### Scenario: Two runs at once
- **WHEN** two runs that apply the settings start together
- **THEN** they apply one after the other, and a single key results

# Tasks

## 1. The presence rule

- [x] 1.1 Write `scripts/agents-tests.sh`: present by directory, present by program, the `codex` of a stub application named by `CODEX_APP`, absent, a given list, an unknown name, the `--agent` options; verify the suite fails for want of the library
- [x] 1.2 Write `scripts/agents.sh`, sourced by the installers and runnable as `agents.sh present` and `agents.sh command <agent>`; verify the suite passes under bash 3.2 and under a recent bash

## 2. The installers

- [x] 2.1 Skills: cover in `skills/skills-link-tests.sh` a shared directory skipped when neither Codex nor Cursor is present and served when one is, and a Claude Code directory skipped when it is absent, under a throwaway `HOME`; make `skills/skills-link.sh` follow the rule; verify the suite passes
- [x] 2.2 Hooks: cover in `hooks/hooks-config-tests.sh` an absent agent whose file and directory are not created, a named agent whose file is created, and a removal that still reaches an absent agent; make `hooks/hooks-config.sh` follow the rule and take its directories from the library; verify the suite passes
- [x] 2.3 Plugins: cover in `plugins/plugins-config-tests.sh` the `codex` of a stub application, an agent present without a program, and presence through the library for the three agents; make `plugins/plugins-config.sh` follow the rule and run the program found; verify the suite passes

## 3. The agents on the command line

- [x] 3.1 `neo`: cover in `bin/neo-tests.sh` `--agent` on `update` and `sync`, next to a version, an unknown name and an option without a name; read the options in `bin/neo`; verify the suite passes and that `scripts/update-tests.sh` shows the list reaching the install
- [x] 3.2 Bootstrap: cover in `scripts/bootstrap-tests.sh` `--agent`, an unknown name and any other argument; read the options in `bootstrap.sh`; verify the suite passes

## 4. The comparison

- [x] 4.1 Cover in `scripts/test_externals.py` an absent agent shown as not installed, for skills and for plugins, and the program found for Codex; make `scripts/externals.py` ask `scripts/agents.sh`; verify the tests pass

## 5. Documentation

- [x] 5.1 Describe in `README.md` the rule, the `--agent` options, the install command of a new machine and of a cloud session, and what each installer does for an absent agent; update `AGENTS.md`; verify no passage still says the three agents are always served

## 6. Integration

- [x] 6.1 Run every suite under bash 3.2 and under a recent bash, `make specs-validate` and the pre-commit checks; verify all pass
- [x] 6.2 Run `make sync-add` in a throwaway `HOME` with no agent program on the `PATH`: empty, then with a Claude Code directory, then with `NEO_AGENTS` naming two agents; verify only the agents present are served and no other directory appears

## Workflow follow-up

- On a machine where Codex lives in its desktop application, check after `neo update` that its plugins are installed and that the application lists them.
- On a machine that has Cursor, check that its hooks and plugins are still installed.
- In a cloud session, check that the install command with `--agent` serves the agent of that session.

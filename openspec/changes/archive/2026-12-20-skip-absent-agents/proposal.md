# Proposal

## Why

The install serves Claude Code, Codex and Cursor without asking whether they are on the machine. Skills and hooks are installed for the three of them whatever happens, so a machine without Cursor ends up with a `~/.cursor` directory; only the plugin install skips an agent, with three unrelated tests, one of which that directory then fools. In the other direction, a Codex that lives inside its desktop application gets no plugin, because its `codex` program is not on the `PATH`.

## What Changes

- One rule decides whether an agent is present, and every installer follows it: an agent is present when its configuration directory exists (`~/.claude`, `~/.codex`, `~/.cursor`) or when the program that drives it is found.
- An agent that is absent is skipped by the skill, hook and plugin installs alike, and nothing is created for it. The skill directory shared by Codex and Cursor is served when either of them is present.
- The `codex` program is looked for on the `PATH`, then inside the desktop application that embeds it. A Codex that is present therefore gets everything, plugins included.
- `neo update`, `neo sync` and `bootstrap.sh` accept `--agent <name>`, once per agent: exactly those agents are served, and what the install needs for them is created. This is how a new machine or a cloud session, where no agent has run yet, is installed. `NEO_AGENTS` carries the same list to `make`.
- `neo versions` shows an absent agent as not installed, and reads the plugins of Codex through the program found for it.
- **BREAKING** for a machine where no agent has run yet and none is on the `PATH`: a plain install now serves no agent there. The install command takes `--agent` for that case.
- Uninstall is unchanged: it removes what was installed, whether or not the agent is still there.

What this change does not establish:

- An install removes nothing an earlier one left for an agent that is now absent. `~/.cursor/hooks.json`, created by earlier releases on machines without Cursor, keeps Cursor present there until that directory is deleted.
- Cursor has no program the install drives, so its presence rests on its directory alone: a Cursor that never started needs `--agent cursor`.
- The embedded `codex` is looked for in `/Applications/ChatGPT.app` only; `CODEX_APP` names another location. Nothing is looked for on Linux beyond the `PATH`.
- The rule was not checked against a real Cursor. The plugin commands of the embedded `codex` are checked by hand on one machine; the suites use stubs.

## Capabilities

### New Capabilities

- `agent-presence`: decides which coding agents a machine has — by directory or program, or from a given list — for every installer and report.

### Modified Capabilities

- `guard-hooks`: hooks are registered for the agents present, no longer for the three whatever the machine holds; nothing is created for an absent agent.
- `skill-installation`: a skill directory is served when an agent that reads it is present, and is not created otherwise.
- `plugin-installation`: presence follows the common rule, and the plugin commands run with the program found for the agent, wherever it is installed.
- `machine-setup`: `neo update`, `neo sync` and the bootstrap accept the list of agents to serve.
- `external-assets`: the comparison shows an absent agent as not installed.

## Impact

- `scripts/agents.sh` (new) and its suite: the rule, the given list, the `--agent` options.
- `skills/skills-link.sh`, `hooks/hooks-config.sh`, `plugins/plugins-config.sh` and their suites: each follows the rule.
- `bin/neo`, `bootstrap.sh` and their suites: the `--agent` options.
- `scripts/externals.py` and its tests: the comparison.
- `README.md`, `AGENTS.md`: the rule, the options, the install command of a new machine.

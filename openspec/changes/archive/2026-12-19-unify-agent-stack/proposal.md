# Proposal

## Why

neo kept its own skills and copies of third-party skills in one directory, with no record of which version of a third-party asset it held, and it only installed for Claude Code. The same skills, guardrails and plugins are wanted in Claude Code, Codex and Cursor, on every computer and in cloud sessions, with third-party assets kept current without manual work.

This proposal was written after the work it describes: the behavior below was specified in a plan, built and tested first, then recorded here so the repository carries its own context.

## What Changes

- Skills are split in two sets installed together: `skills/own` for the ones written here and `skills/external` for the ones vendored from elsewhere. `pr-writer`, a copy of a third-party skill, moves to the external set. **BREAKING**: every skill path changes, so an existing install must be linked again.
- The skill installer serves Claude Code, Codex and Cursor instead of Claude Code alone, and never overwrites what it did not install.
- The two guard hooks are registered for Codex and Cursor as well, and give each agent the verdict in the form it expects. Until now they let every Cursor command through.
- Third-party skills are vendored with a lock file that pins each one, starting with Archify 3.4.0, Archify PR and the upstream `pr-writer`.
- The version of every external asset is recorded in a generated `EXTERNALS.md`, and a command compares the repository with what each agent has installed.
- Plugins are introduced: one declaration lists them, the marketplace file of each agent is generated from it, and they are installed through each agent's own mechanism. Postman is the first plugin.
- A scheduled workflow looks for new versions of the external assets every week and opens a pull request, which it can merge itself once the checks pass.
- One command installs everything on a new computer or in a cloud session, and a `neo` command keeps a machine current.
- The test suites, which never ran in CI, now run on Linux and macOS for every pull request.

## Capabilities

### New Capabilities

- `skill-installation`: installing the union of own and external skills into the skill directories of the coding agents, and removing them.
- `guard-hooks`: registering the guard hooks in each agent's configuration, and the verdict a guard gives each agent.
- `external-assets`: vendoring third-party skills and plugins at a pinned revision, reporting their versions, and detecting drift.
- `plugin-installation`: declaring plugins once and installing them for each agent present.
- `external-updates`: looking for new versions of the external assets on a schedule and proposing or merging the update.
- `machine-setup`: installing everything on a machine with one command and keeping it current.

### Modified Capabilities

None: the repository had no specs before this change.

## Impact

- **Layout**: `skills/` gains `own/` and `external/`; new `plugins/`, `bin/` and `scripts/` directories; generated `EXTERNALS.md` and three `marketplace.json` files at the root.
- **User machine**: `~/.claude/skills`, `~/.agents/skills`, `~/.claude/settings.json`, `~/.codex/hooks.json`, `~/.cursor/hooks.json`, `~/.cursor/plugins/local`, the plugin stores of Claude Code and Codex, and `~/bin/neo`.
- **CI**: a `tests` workflow on Linux and macOS and an `external-update` workflow; `pre-commit` and `tests` can be dispatched manually.
- **Dependencies**: the `skills` CLI and Node.js to add or update an external skill only; `uv` to generate the reports; `jq`, `git` and `make` to install. gitleaks is installed when missing.
- **Repository size**: the vendored copies are committed. Archify alone is 26 MB and is added to the history again at each new version.
- **Security**: third-party code that runs on the machine — scripts, hooks, MCP servers — now enters the repository automatically. See `design.md` for what bounds it.

## What this change does not establish

- No cloud session was started. Whether a setup script's user-level skills, hooks and plugins are picked up by Claude Code and Codex cloud sessions is undocumented and unverified; Cursor documents that its cloud agents ignore user-level hooks and local plugins.
- Cursor was never driven end to end, and Codex only for plugins. The Cursor paths and the Codex hooks follow the published formats and are covered by the test suites alone.
- The `external-update` workflow ran once on GitHub, on demand, and found nothing to update. Opening a pull request, starting its checks and merging it have not been exercised.
- Skills written for Claude Code keep relying on features the other agents lack; making them portable is out of scope.

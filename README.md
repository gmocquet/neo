# neo

Agentic Engineering — Disciplined Assistant Agent System for EMs and Developers

## What is neo?

`neo` is the central, versioned home for the assets that power my agentic coding
tools — [Claude Code](https://claude.com/claude-code), Codex and Cursor. Today it
stores **skills** (reusable agent capabilities), **hooks** (deterministic
guardrails around tool calls) and **plugins** (bundles of skills, hooks and MCP
servers); over time it will grow into more AI helpers.

Everything here is designed to be installed at the **user level** of the coding
agent (`~/.claude` for Claude Code), so the assets are available in every project
you work on — not per-repository: skills are symlinked into `~/.claude/skills`
(Claude Code) and `~/.agents/skills` (Codex, Cursor), hooks are registered in
the user-level configuration of each agent (`~/.claude/settings.json`,
`~/.codex/hooks.json`, `~/.cursor/hooks.json`). Only the agents present on the
machine are served — see [Which agents are served](#which-agents-are-served).

Skills and plugins come in two sets, installed together: **own** ones, written
here, and **external** ones, vendored from elsewhere and never edited by hand.
Plugins are installed through each agent's own plugin mechanism, this
repository being their marketplace.

## Who is it for?

- **Developers** using an agentic coding assistant day to day: codebase analysis,
  review reports, PR authoring.
- **Engineering Managers** — notably those hiring tech profiles such as Data
  Engineers or Platform Engineers: several skills analyze take-home assignment submissions and generate
  automated, scored review reports.

## What you will find

```
neo/
├── AGENTS.md         # directives for AI coding agents working on this repo
├── CHANGELOG.md      # one section per release — written by the release workflow
├── CONTRIBUTING.md   # from a branch to a published release
├── EXTERNALS.md      # versions of the vendored assets — generated, never edited
├── bootstrap.sh      # one command for a new computer or a cloud session
├── bin/neo           # the `neo` command: neo update, neo sync, neo versions
├── bin/openspec      # the OpenSpec CLI at its pinned version
├── licenses/         # licenses of vendored assets whose copy does not include one
├── openspec/         # specs of what neo must do, and the archived changes behind them
│   ├── config.yaml     # project constraints given to every OpenSpec artifact
│   ├── specs/          # one spec per capability — the current contract
│   └── changes/archive/  # each completed change: proposal, design, tasks, spec deltas
├── .agents/skills/ .claude/skills/
│                     # OpenSpec's own skills for working on this repo — generated
├── Makefile          # `make sync-add` — install the skills and hooks; `make test`
├── .github/
│   ├── repo-settings/  # GitHub repo configuration as code (export / apply)
│   └── workflows/      # pre-commit and tests on every pull request; release on every merge;
│                       # workflow-* files are reusable workflows, called by the others
├── hooks/            # Claude Code hooks — deterministic guardrails
│   ├── hooks-config.sh
│   ├── no-ai-attribution-on-commit/
│   └── no-secrets-on-commit/
├── plugins/
│   ├── plugins.json      # the plugins, their pinned release and the agents they target
│   ├── plugins-config.sh # installs them for the agents present
│   ├── own/              # plugins written here (none yet)
│   └── external/         # plugins vendored from elsewhere — never edit by hand
│       └── postman/
├── .claude-plugin/ .agents/plugins/ .cursor-plugin/
│                     # one marketplace.json per agent — generated, never edited
├── scripts/          # agents.sh (which agents the machine has), externals.py (versions, marketplaces,
│                     # plugin updates), update.sh, pinned gitleaks installer
└── skills/
    ├── skills-link.sh  # installs the union of own + external
    ├── own/            # skills written here
    │   ├── ask-questions-about-codebase/
    │   ├── create-review-about-codebase/
    │   ├── neo-challenge-review/
    │   ├── neo-feature-fanout/
    │   ├── neo-pr-feedbacks-review/
    │   ├── neo-pr-rebase/
    │   ├── neo-pr-review/
    │   ├── neo-session-handover/
    │   └── neo-session-takeover/
    └── external/       # skills vendored from elsewhere — never edit by hand
        ├── skills-lock.json  # source and pinned revision of each one
        └── .agents/skills/
            ├── archify/
            ├── archify-pr/
            ├── pr-writer/
            └── …         # the 27 skills of mattpocock/skills
```

### Skills catalog

#### Own skills (`skills/own/`)

| Skill                          | Audience          | What it does                                                                                                                                                                                                                                                            |
| ------------------------------ | ----------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `neo-challenge-review`         | EMs / hiring managers | Critical, scored review of a candidate's take-home tech-challenge submission. Fans out one agent per indicator (DevEx, AI usage rate & quality, security, production readiness, automation, tests, challenge coverage, runability), optionally builds blind AI baseline implementations to separate candidate contributions from AI contributions, and produces a scored report with a radar chart plus 10 interview questions. Depth is tunable: `analyze`, `run`, or `benchmark`. |
| `neo-feature-fanout`           | Developers & EMs  | Turns a list of features into independent units of work — one change proposal, one worktree, one agent, one pull request each — and dispatches them in parallel. Maps features to changes by evidence rather than one-to-one, plans the waves around the file collisions they would cause, serialises whatever shares a database, a port or a generated artifact, and reports the merge order once the pull requests are open. Never merges. |
| `ask-questions-about-codebase` | Developers & EMs  | Analyzes a codebase and generates critical questions about architecture decisions, project structure, local development setup, and engineering best practices. Focused on Python and Infrastructure as Code (Terraform/OpenTofu) projects.                               |
| `create-review-about-codebase` | Developers & EMs  | Companion of `ask-questions-about-codebase`: combines the generated questions with your manual notes (`.data/my-notes.md`) into a final codebase review report.                                                                                                          |
| `neo-pr-feedbacks-review`      | Developers        | Closes the review loop of an open pull request: collects every comment (inline threads, review remarks, PR comments) from colleagues and AI reviewers alike, judges each one against the project's architecture, specs, rules and ecosystem, and sorts it into `accepted`, `nice-to-have`, `out-of-scope`, `context-gap` or `not-applicable`. Shows the verdict table, waits for the go-ahead, lands each accepted point in a dedicated commit, pushes, replies with clickable commit links, and resolves every thread that has no pending question. `--mode rush\|polish` decides the nice-to-haves. |
| `neo-pr-review`                | Developers        | Evidence-based, blameless review of the open pull request on the checked-out branch: gathers the PR context, reviews only the diff against the main branch, reports correctness, recovery, security, operability, contract, testing and unnecessary-complexity findings, and coaches the author with the smallest coherent safe fix — without implementing it. |
| `neo-pr-rebase`                | Developers        | Rebases the checked-out feature branch onto the freshest remote target branch, resolves the conflicts on its own, runs the project's local test suite and force-pushes with `--force-with-lease`. Never pushes a branch whose tests fail; every repair beyond the conflict lands in a dedicated, revertible commit. |
| `neo-session-handover`         | Developers & EMs  | Compacts the current conversation into a cleaned, full-fidelity context snapshot another agent can pick up, stripping the noise without losing goal-relevant information, then reviews it five times against the session and asks about what it cannot decide to keep. |
| `neo-session-takeover`         | Developers & EMs  | Resumes work from the latest handover snapshot: reads the context, verifies the environment (CLIs, MCPs, current-step status) against reality and briefs where the work stands. |

#### External skills (`skills/external/`)

Vendored copies of skills maintained elsewhere. Their current versions are in
[EXTERNALS.md](EXTERNALS.md).

| Skill        | Source                                                  | What it does |
| ------------ | ------------------------------------------------------- | ------------ |
| `archify`    | [archify.si](https://archify.si)                        | Turns requirements, Mermaid or code into architecture, workflow, sequence, data-flow, lifecycle, ERD, class, tree, timeline or waterfall diagrams, as standalone HTML with image, SVG and video export. |
| `archify-pr` | [archify.si](https://archify.si)                        | Explains branch changes, diffs and pull requests with architecture, workflow, sequence, ERD or lifecycle diagrams. Requires `archify`. |
| `pr-writer`  | [getsentry/skills](https://github.com/getsentry/skills) | Creates and updates GitHub pull requests (via the `gh` CLI) with consistent titles, descriptions, and issue references. |

##### Skills of `mattpocock/skills`

The set [Matt Pocock](https://github.com/mattpocock/skills) promotes, under the
[MIT license](licenses/mattpocock-skills.txt); the drafts and the frozen tools
of that repository are left out.
They cover the way from an idea to a merged change: align, specify, split into
tickets, implement, review.

Run by you only — type their name:

| Skill | What it does |
| ----- | ------------ |
| `ask-matt` | Tells which of these skills or flows fits the situation. |
| `grill-me` | Interviews you about a plan or a design until every branch of it is resolved. |
| `grill-with-docs` | Same interview, which also writes the glossary and the ADRs of the project. |
| `handoff` | Compacts the conversation into a handoff document for another agent. |
| `implement` | Builds the work described by a spec or a set of tickets, with `tdd` and `code-review`. |
| `implement-spec` | Implements a whole spec on one integration branch, running subagents over its tickets. |
| `improve-codebase-architecture` | Scans a codebase for modules worth deepening, as an HTML report. |
| `retro` | Suggests improvements to the agent's environment after a session. |
| `setup-matt-pocock-skills` | Configures a repository for these skills: issue tracker, triage labels, docs layout. Run it once per repository, first. |
| `teach` | Teaches a skill or a concept over several sessions, in the current directory. |
| `to-questionnaire` | Turns a decision you cannot take alone into a questionnaire for the person who can. |
| `to-spec` | Turns the conversation into a spec, published to the issue tracker. |
| `to-tickets` | Breaks a plan or a spec into tickets that declare what blocks them. |
| `triage` | Moves issues and external pull requests through a set of triage roles. |
| `wait-what` | Asks the agent to explain its last message again, in plain English. |
| `wayfinder` | Plans work too large for one session as a map of decision tickets. |

Run by you, or by the agent when the task calls for it:

| Skill | What it does |
| ----- | ------------ |
| `code-review` | Reviews the changes since a fixed point along two axes: the repository's standards and the originating spec. |
| `codebase-design` | Vocabulary and discipline for designing deep modules. |
| `diagnosing-bugs` | Diagnosis loop for hard bugs and performance regressions. |
| `domain-modeling` | Builds and sharpens the domain model of a project, its glossary and its ADRs. |
| `grilling` | The interview the `grill-*` skills are built on. |
| `pr` | The shape of a pull request body: visual summary, evidence, merge danger. |
| `prototype` | Builds a throwaway prototype that answers a design question. |
| `research` | Researches a question in primary sources and writes a cited Markdown file. |
| `tdd` | Test-driven development, one red-green-refactor slice at a time. |
| `wizard` | Generates a bash wizard for the steps only a human can perform. |
| `writing-for-agents` | How to write documents for agents: skills, `AGENTS.md`, `CLAUDE.md`. |

In Claude Code, a user-level skill takes precedence over a bundled one of the
same name: `/code-review` runs the skill above. The `/review` alias is the way
to the bundled review.

### Plugins catalog

External plugins (`plugins/external/`), pinned to a release. Their current
versions are in [EXTERNALS.md](EXTERNALS.md).

| Plugin    | Source                                                                      | Agents                     | What it brings |
| --------- | --------------------------------------------------------------------------- | -------------------------- | -------------- |
| `postman` | [postmanlabs/postman-plugin](https://github.com/postmanlabs/postman-plugin) | Claude Code, Codex, Cursor | Postman from the agent: skills for collections, tests, mocks, documentation and code sync, a session-start hook and the remote Postman MCP server (`mcp.postman.com`). Sign in to Postman from each agent; no credential lives in this repository. |

### Hooks catalog

Hooks are deterministic guardrails: unlike an instruction in `AGENTS.md` (which the
model can forget or misapply), a hook is a script the agent's harness runs on
every matching tool call — its verdict is enforced, not suggested. The same
scripts serve Claude Code, Codex and Cursor: `hooks/hook-lib.sh` absorbs the
differences between their input and output contracts.

| Hook                   | Event               | What it does                                                                                                                                                                                                                                 |
| ---------------------- | ------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `no-secrets-on-commit` | before a shell command | Blocks any agent `git commit` when [gitleaks](https://gitleaks.io) finds a secret in the staged changes (fail-closed if gitleaks is missing). Known-fake credentials can be allowlisted per repo via `.gitleaks.toml` or a `gitleaks:allow` comment. |
| `no-ai-attribution-on-commit` | before a shell command | Blocks `git commit` and `gh pr create/edit` commands whose message or description carries an AI attribution (`Co-Authored-By: Claude`, "Generated with Claude Code", "Powered by Claude", ...). A plain mention of Claude Code in a message is not affected. |

## Getting started

### Prerequisites

Install instructions are provided per OS (Linux and Windows will come later).

#### macOS

| Requirement                                        | Description                                                                             | Install command                |
| -------------------------------------------------- | --------------------------------------------------------------------------------------- | ------------------------------ |
| [Homebrew](https://brew.sh)                         | macOS package manager used to install the requirements below                            | see [brew.sh](https://brew.sh) |
| [Claude Code](https://claude.com/claude-code)       | The coding agent that discovers and runs the skills (any skill-capable agent works)      | `brew install --cask claude-code` |
| [`git`](https://git-scm.com)                        | Clones and updates this repository                                                      | `brew install git`             |
| `make`                                              | Runs the install targets (`make skills-link` / `make skills-unlink`); ships with the Xcode Command Line Tools | `xcode-select --install`  |
| [GitHub CLI](https://cli.github.com) (`gh`)         | Drives GitHub from the terminal — required by the `pr-writer` skill and the automated commit/PR workflow | `brew install gh` |
| [`gitleaks`](https://gitleaks.io)                   | Secret scanner — required by the `no-secrets-on-commit` hook (which fails closed without it) | `brew install gitleaks`   |
| [`jq`](https://jqlang.org)                          | JSON processor — used by the hooks to parse the tool-call input and by `make hooks-add` / `make hooks-remove` to edit the settings file | `brew install jq` |
| [`pre-commit`](https://pre-commit.com)              | Git hooks manager for this repository's `.pre-commit-config.yaml` checks (contributors only) — pinned locally in `pyproject.toml` / `uv.lock`, run via `uv`, no separate install | provided by `uv` (`make pre-commit-install`) |
| [`uv`](https://docs.astral.sh/uv/)                  | Python toolchain — runs the repo-settings automation and the project's pinned `pre-commit` (installs their pinned Python and deps) | `brew install uv`              |

To use the assets, only `git`, `make` and `jq` are required: `gitleaks` is
installed by the bootstrap when missing, and the agents you do not have are
skipped. `uv`, `pre-commit` and `gh` are for working on this repository;
[Node.js](https://nodejs.org) 22.20 or later is only needed to add or update an
external skill and to run OpenSpec, which `make test` does.

### Install

One command, the same on a new computer and in a cloud session:

```bash
git clone --depth 1 https://github.com/gmocquet/neo.git ~/.neo && ~/.neo/bootstrap.sh
```

`bootstrap.sh` checks the required tools, installs the pinned gitleaks when it
is missing (the `no-secrets-on-commit` hook blocks every commit without it),
then runs `make sync-add`. Everything else in this section is what that command
does, piece by piece.

It installs for the agents present on the machine. Where no agent has run yet,
name the ones to serve — see [Which agents are served](#which-agents-are-served):

```bash
git clone --depth 1 https://github.com/gmocquet/neo.git ~/.neo && ~/.neo/bootstrap.sh --agent claude --agent codex
```

To work on the repository itself, clone it where you like and set up the
toolchain once — pinned Python dependencies and git hooks:

```bash
git clone git@github.com:gmocquet/neo.git && cd neo
make init
```

Then install the AI assets at the user level, using **one** of the two
approaches below.

#### Option 1 — everything at once (automated, recommended)

```bash
make sync-add      # symlink every skill, register every hook, install every plugin
make sync-remove   # undo all of it
```

`sync-add` runs `skills-link`, `hooks-add`, `plugins-add` and `neo-link`
together; `sync-remove` runs their counterparts. It installs only the
user-level AI assets — the repo-settings automation is separate.

### Which agents are served

An install serves the agents it finds on the machine and creates nothing for
the others. An agent is **present** when its configuration directory exists or
when the program that drives it is found:

| Agent       | Configuration directory        | Program                                                                                     |
| ----------- | ------------------------------ | ------------------------------------------------------------------------------------------- |
| Claude Code | `~/.claude`                    | `claude` on the `PATH`                                                                      |
| Codex       | `~/.codex` (or `CODEX_HOME`)   | `codex` on the `PATH`, else the one embedded in the ChatGPT desktop app (`/Applications/ChatGPT.app`, or `CODEX_APP`) |
| Cursor      | `~/.cursor` (or `CURSOR_HOME`) | none — its plugins are copied                                                               |

An agent that is absent is reported as `SKIP`: no skill directory, no hooks
file and no plugin are created for it. `~/.agents/skills` is shared by Codex
and Cursor, so it is served as soon as one of them is present. A Codex that
only lives in the ChatGPT desktop app is present, and gets everything, plugins
included.

On a machine where no agent has run yet — a new computer, a cloud session —
nothing shows which agents will be used, so name them, once per agent:

```bash
~/.neo/bootstrap.sh --agent claude --agent codex   # first install
neo update --agent claude --agent cursor           # update, then install for those two
neo sync --agent codex                             # install without updating
NEO_AGENTS="claude cursor" make sync-add           # the same list, for any make target
```

The list **replaces** the detection: exactly those agents are served, and what
the install needs for them is created. A name that is not an agent stops the
command before anything is written. Nothing records the choice — an agent that
was named gets its directory, and the next plain `neo update` finds it by that.

Two things an install never does:

- it removes nothing that an earlier install left for an agent that is now
  absent — `make sync-remove` does, and covers the three agents whatever the
  machine holds;
- it does not tell a leftover directory from a real agent: releases up to
  `v0.2.0` created `~/.cursor` on every machine, so delete that directory on a
  machine without Cursor for Cursor to be skipped there.

### The `neo` command

`make sync-add` also links `bin/neo` into `~/bin` when that directory exists
(`NEO_BIN_DIR` picks another one; a `neo` already there is never overwritten).
It is a thin front for the Makefile, usable from anywhere:

| Command        | Runs               | What it does                                                    |
| -------------- | ------------------ | --------------------------------------------------------------- |
| `neo update`   | `make update`      | install the latest release, then reinstall everything           |
| `neo update vX.Y.Z` | `make update VERSION=vX.Y.Z` | install that release and stay on it                   |
| `neo update latest` | `make update VERSION=latest` | follow the latest release again                       |
| `neo sync`     | `make sync-add`    | install everything                                              |
| `neo update --agent <name>` | `NEO_AGENTS=<name> make update` | the same update, installing for the agents named, once per agent |
| `neo sync --agent <name>` | `NEO_AGENTS=<name> make sync-add` | install everything for the agents named            |
| `neo unsync`   | `make sync-remove` | remove everything this repository installed                     |
| `neo version`  | `make version`     | print the release this checkout is on                           |
| `neo versions` | `make versions`    | compare the repository with what each agent has installed       |
| `neo home`     | —                  | print where the repository lives                                |
| `neo`          | `make help`        | list every command; any other make target works the same way    |

### Keep a machine up to date

```bash
neo update
```

It fetches `main` and the release tags over HTTPS — anonymous, so it works
unattended and on a machine without your SSH setup — brings the checkout to the
**latest release** as a fast-forward, then reruns `make sync-add`: skills follow
at once through their symlinks, plugin copies are refreshed, hooks stay
registered. A commit that is merged but not released yet is not installed; a
repository without any release follows the tip of `main`. `neo version` tells
which release the machine is on, for example `v0.3.1`, or `v0.3.1 (+2 commits)`
on a checkout that is ahead of its last release. A checkout that is on another
branch or has local changes is left exactly as it is, and one that diverged
from `main` fails rather than being merged. There is no background job: add
`neo update` to whatever script you already run to update your machine.

### Stay on a chosen release

```bash
neo update v0.3.1    # install that release and stay on it
neo version          # v0.3.1 (pinned)
neo update latest    # follow the latest release again
```

Asking for a version pins the checkout: it is left detached on that tag, and
`neo update` without a version keeps it there while still reinstalling
everything. The pin is that state of the checkout — there is no configuration
file to keep in step. Going back to an older release only happens this way, on
request. To install a chosen release from the start, clone its tag:

```bash
git clone --depth 1 --branch v0.3.1 https://github.com/gmocquet/neo.git ~/.neo && ~/.neo/bootstrap.sh
```

Releases up to `v0.1.3` do not know how to lift a pin: from one of them, run
`git -C "$(neo home)" checkout main`, then `neo update`.

### Cloud sessions

No cloud product carries your personal settings over, so paste the install
command into the setup script of each environment. The agent has not run yet
when that script does, so the command names it:

```bash
git clone --depth 1 https://github.com/gmocquet/neo.git ~/.neo && ~/.neo/bootstrap.sh --agent claude
```

| Product     | Option           | Where the script goes                                   | What to expect                                                                                                    |
| ----------- | ---------------- | ------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| Claude Code | `--agent claude` | the environment's setup script                          | skills, hooks and plugins installed this way are **to be confirmed** on a first session                           |
| Codex       | `--agent codex`  | the environment's setup script                          | user-level skills and hooks are **to be confirmed**; internet is cut after setup by default                        |
| Cursor      | `--agent cursor` | the dashboard, or `.cursor/environment.json` in a repo  | user-level hooks are **not** loaded and local plugins neither: add this repository as a marketplace on your account |

Environments are cached, so an update can take a day or two to show up. Where
a product ignores user-level assets, the fallback is to install them in the
working repository (`.claude/skills`, `.agents/skills`, `.cursor/hooks.json`).
For the Postman plugin, allow `mcp.postman.com` in the network rules.

#### Option 2 — per asset (manual)

The individual targets are still available when you want finer control over what
is installed. Every skill — own and external — is symlinked into
`~/.claude/skills` (Claude Code) and `~/.agents/skills` (Codex, Cursor), each
directory only when an agent that reads it is present:

```bash
make skills-link     # symlink every skill
make skills-unlink   # remove those symlinks
```

Because the skills are **symlinked** (not copied):

- `git pull` updates every installed skill in place — no re-install step;
- any local edit in this repository is live in the agent immediately.

After adding or updating skills, reload them in your coding agent so it picks up
the changes (`/reload-skills` in Claude Code); new sessions load them automatically.

`make skills-link` is idempotent and safe:

- it refreshes the symlinks it owns and removes the one of a skill that left
  the repository;
- it never overwrites a real file or directory, nor a live symlink installed
  by something else — it skips it and warns you so you can resolve the
  conflict manually;
- it aborts before writing anything when the same skill name exists in both
  `skills/own` and `skills/external`.

Hooks are registered separately — see [Enable the hooks](#enable-the-hooks) below.

### Verify

```bash
ls -l ~/.claude/skills ~/.agents/skills
```

Then start Claude Code and type `/` — the skills appear in the command list
(e.g. `/neo-challenge-review`). You can also run `/skills` to list every skill
Claude Code has picked up: if everything is OK, all the skills of this
repository are listed there.

### Enable the git hooks (contributors)

The repository ships a [pre-commit](https://pre-commit.com) configuration
(secret scanning with gitleaks, YAML/JSON sanity checks, whitespace and
line-ending hygiene, GitHub Actions workflow linting). **`make init` already
installs these git hooks** — this is only needed if you skipped `init` or want to
reinstall them:

```bash
make pre-commit-install
```

This runs the project's pinned `pre-commit` (via `uv run`) to install the git
hooks for the `pre-commit`, `commit-msg`, and `pre-push` stages. It only requires
`uv`; pre-commit itself is pinned in `pyproject.toml` / `uv.lock`.

### Enable the hooks

Unlike skills, hooks are not discovered from a directory: they are registered in
the user-level configuration of each agent, so the guardrails protect **every**
repository you work on. **Option 1** (`make sync-add`) already does this; the
targets below are **Option 2**, for managing the hooks on their own:

```bash
make hooks-add     # register every hook of this repo, for the agents present
make hooks-remove  # unregister exactly those hooks
```

| Agent       | File                      | Override               | Shell tool | Verdict                           |
| ----------- | ------------------------- | ---------------------- | ---------- | --------------------------------- |
| Claude Code | `~/.claude/settings.json` | `CLAUDE_SETTINGS_FILE` | `Bash`     | exit code (2 blocks)              |
| Codex       | `~/.codex/hooks.json`     | `CODEX_HOOKS_FILE`     | `Bash`     | exit code (2 blocks)              |
| Cursor      | `~/.cursor/hooks.json`    | `CURSOR_HOOKS_FILE`    | `Shell`    | JSON on stdout (exit 2 blocks too) |

Both targets edit each file surgically with `jq` (each hook declares itself in
a `hook.json` manifest, translated to each agent's layout): the file of an
agent that is present is created if missing, the rest of your configuration is
never touched, `hooks-add` is idempotent, and `hooks-remove` only deletes
entries pointing into this repository. An agent that is absent is skipped by
`hooks-add`, which creates neither its file nor its directory; `hooks-remove`
covers the three files whatever the machine holds.

Hooks are loaded at session startup: restart the agent (or start a new session)
for the registration to take effect. Two agent-specific notes:

- **Codex** runs a hook only once you have reviewed and trusted it: run
  `/hooks` in Codex after the first install, and again whenever a hook
  definition changes.
- **Cursor** can also import Claude Code's hooks ("Include third-party
  plugins, skills, and other configs" in its settings). With that import on,
  each guard runs twice — harmless, but you can turn the import off.

### Install the plugins

**Option 1** (`make sync-add`) already does this; to manage the plugins on their
own:

```bash
make plugins-add     # install every plugin, for the agents present
make plugins-remove  # uninstall exactly those
```

This repository is the plugin marketplace of the three agents. An agent that is
not installed is skipped. The plugin commands run with the program found for
the agent — for Codex, `codex` on the `PATH`, else the one embedded in the
ChatGPT desktop app — and an agent whose directory exists while no program can
be found for it is reported and gets no plugin.

| Agent       | How a plugin is installed                                                               | After a `git pull`                |
| ----------- | --------------------------------------------------------------------------------------- | --------------------------------- |
| Claude Code | `claude plugin marketplace add <repo>` then `claude plugin install <name>@neo`           | read in place — nothing to redo   |
| Codex       | `codex plugin marketplace add <repo>` then `codex plugin add <name>@neo`                 | re-run `make plugins-add`         |
| Cursor      | copied into `~/.cursor/plugins/local/<name>` (Cursor ignores a symlink that leaves it)   | re-run `make plugins-add`         |

A Cursor copy that was not installed from this repository is never overwritten:
it is reported, and removing it is up to you. Hosted Cursor cloud agents do not
load local plugins at all — add this repository as a marketplace on your Cursor
account for those.

`plugins/plugins.json` is the single source: the three `marketplace.json` files
are generated from it by `make externals`, and `make plugins-update` vendors the
latest stable release of each plugin (pre-releases are ignored) at its exact
commit.

### External assets and their versions

External skills are added and updated with the [`skills`](https://github.com/vercel-labs/skills)
CLI, run from `skills/external/` so that it writes there and nowhere else. The
copies are committed, so an install needs neither Node nor the network:

```bash
cd skills/external
npx skills@1.11.0 add <source> --skill <name> -p -a codex -y   # add
cd ../.. && make externals                                       # refresh EXTERNALS.md
make externals-update                                            # update everything, skills and plugins
```

`skills-lock.json` pins each skill to a commit or a content digest. Never edit
a vendored file by hand: it would no longer match its pinned hash and would be
overwritten by the next update. The pre-commit formatting hooks skip
`skills/external/` for the same reason; gitleaks still scans it.

Two views of the versions:

```bash
cat EXTERNALS.md   # what the repository holds — also readable on GitHub
make versions      # the repository against what each agent has installed
```

`make versions` flags, for each agent, an asset that is `MISSING` or installed
`OUTSIDE NEO` (a real copy that the installer will not overwrite), and whether
that copy `DIFFERS` from the repository's. The version is read from the asset's
own files; one that declares none is identified by its pinned commit instead of
an invented number. The columns of an agent that is absent read `not installed`;
`not checked` means the agent is there but the state of its plugins could not
be read. `make externals-check` — part of `make test` — fails when
`EXTERNALS.md` was edited by hand or a vendored copy is not locked.

### Automatic updates

`make externals-update` brings every external skill and plugin to its latest
upstream version and regenerates the derived files. The `external-update`
workflow runs it **every Thursday at 02:00 UTC** (03:00 in Paris in winter,
04:00 in summer) and on demand from the Actions tab, scans the result with
gitleaks, and opens a pull request listing the version changes — for example
`archify 3.4.0 → 3.5.0`. Nothing happens when nothing changed.

What comes next depends on the `NEO_UPDATE_TOKEN` repository secret:

| `NEO_UPDATE_TOKEN` | Who opens the pull request | Checks                         | Merge                                  |
| ------------------ | -------------------------- | ------------------------------ | -------------------------------------- |
| not set            | the built-in Actions token | dispatched by the workflow     | manual                                 |
| set                | you, through the token     | triggered by the pull request  | automatic, once the checks have passed |

Without the secret, the repository setting *Settings → Actions → General →
Allow GitHub Actions to create and approve pull requests* must be on, or the
workflow cannot open its pull request.

With the secret the update merges itself: `main` requires an approval that a
pull request author cannot give, so the workflow merges as you, with the bypass
your role already has. The token is a fine-grained PAT limited to this
repository, with **Contents** and **Pull requests** read/write:

```bash
make externals-token-set     # open the pre-filled PAT page, then store the secret
make externals-token-delete  # go back to manual merges
```

An automatic merge means third-party code — scripts, hooks, MCP servers — lands
on `main` with no human review; the remaining controls are the pinned
revisions, gitleaks, the test suites and the trust placed in each publisher.
The pull request stays as the trace, the merge is refused if it touches
anything but the vendored trees and generated files, and reverting it undoes
the update. Nothing reaches a machine until `main` is pulled there.

### Specs and changes (OpenSpec)

What neo must do is written down as specs, and every change of behavior goes
through [OpenSpec](https://github.com/Fission-AI/OpenSpec): a proposal, the
spec deltas, a design and a task list, then the implementation, then an archive
that folds the deltas into the specs. The context of a change stays in the
repository next to the code it produced.

| Where                          | What                                                                  |
| ------------------------------ | --------------------------------------------------------------------- |
| `openspec/specs/<capability>/` | the current contract: requirements and their scenarios                |
| `openspec/changes/<name>/`     | a change in progress                                                  |
| `openspec/changes/archive/`    | completed changes, dated, with their proposal, design and tasks       |
| `openspec/config.yaml`         | constraints every artifact must respect (public repo, bash 3.2, ...)  |

OpenSpec is pinned: `bin/openspec` runs one exact version through `npx`, so the
specs are always read and written by the version they were authored with, and
no global install is needed (Node.js 22.20 or later).

```bash
bin/openspec list --specs     # the capabilities and their requirement counts
bin/openspec list             # changes in progress
make specs-validate           # every spec and change, strict mode — also part of make test
```

In an agent, the workflow is driven by the skills OpenSpec generated under
`.agents/skills` (linked from `.claude/skills`): `openspec-propose` writes the
planning artifacts and `openspec-apply-change` implements the tasks. Closing
the change is not a manual step: the release that follows the merge archives
every change whose tasks are all complete. To upgrade OpenSpec, change the
version in `bin/openspec`, run `bin/openspec update` to regenerate those
skills, then `make specs-validate`.

The first archived change, `unify-agent-stack`, records the work that split
the skills in two sets and brought Codex, Cursor, plugins and automatic
updates in. It was written after that work, from its plan.

### Releases

A release is made in two stages: the release workflow creates the tag, then
each machine takes it with `neo update`, which installs the latest release or
the one the machine is [pinned to](#stay-on-a-chosen-release).

Every pull request merged into `main` is released automatically. The release
reads all the commits of the pull request, computes the next
[semantic version](https://semver.org) from the strongest one, writes a section
of [CHANGELOG.md](CHANGELOG.md), archives the completed OpenSpec changes,
commits that on `main` and tags it `vX.Y.Z`. The tag holds the pull request,
its changelog section and the archive. The archive is a workflow of its own,
`workflow-openspec-archive.yml`, which the release calls and gives no secret.

```bash
git tag --list 'v*' --sort=-v:refname | head   # the releases, newest first
git show v0.0.1 --stat                          # what one release contains
```

[CONTRIBUTING.md](CONTRIBUTING.md) describes the whole flow: the commit format
and the version it produces, the squash merge, what the release does, the key
it pushes with and what to do when a release does not happen.

### Run the tests

```bash
make test
```

It runs every `*tests.sh` suite (skills installer, hooks, plugins, scripts,
externals report, specs, release rules, repository settings). The suites
only touch throwaway directories — never your real `~/.claude` or
`~/.agents` — and also run in CI on Linux and macOS for every pull request.

### Use another agent or target directory

The destinations are overridable, so the same repository can serve any agent
that discovers user-level skills from a directory:

```bash
CLAUDE_SKILLS_DIR=/path/to/claude/skills AGENTS_SKILLS_DIR=/path/to/agents/skills make skills-link
```

A directory is still only served when an agent that reads it is present:
`NEO_AGENTS="claude codex"` names the agents when the machine does not show
them.

### Uninstall

Remove everything installed above with **Option 1** — `make sync-remove` (unlinks
the skills and unregisters the hooks), for the three agents whether or not they
are still on the machine. Or, per asset (**Option 2**), remove just the skill
symlinks — the repository copies are untouched:

```bash
make sync-remove     # skills + hooks (Option 1)
make skills-unlink   # skills only  (Option 2)
```

`make skills-unlink` is as careful as `make skills-link`: it only removes symlinks that point
into this repository, and leaves anything else in the skill directories alone.

## Repository settings as code

The repository's GitHub configuration — core settings/features, rulesets,
outside collaborators and managed deploy keys — is versioned under `.github/repo-settings/repo-settings.json`
and validated against `repo-settings.schema.json`. This makes the repo
reproducible: the whole configuration can be re-applied to a fresh repo. The
engine is a small [uv](https://docs.astral.sh/uv/) project
(`.github/repo-settings/`) driving the GitHub API through `gh`.

```bash
make repo-settings-export    # live repo -> repo-settings.json (manual; run when you change config in the UI)
make repo-settings-validate  # validate repo-settings.json against the schema
make repo-settings-diff      # show drift between repo-settings.json and the live repo (check before pushing)
make repo-settings-apply     # repo-settings.json -> live repo
```

Target another repo with `make repo-settings-diff REPO=owner/name`.

**GitOps** — pushes touching `.github/repo-settings/**` trigger
`.github/workflows/repo-settings.yml`: on a **non-`main` branch** the CI reports
the drift (a preview of what merging will change); on **`main`** it applies
`repo-settings.json` to the repo. The **export stays manual**.

The CI needs a repository secret **`REPO_SETTINGS_TOKEN`**: a fine-grained PAT
scoped to this repo with the **Administration** permission (read for `diff`,
read/write for `apply`) — the built-in `GITHUB_TOKEN` cannot be granted the
Administration permission, so it cannot read or write rulesets. Until the secret
is configured, the CI job **fails** with an explicit error. Because a deploy key
is declared, the token also needs the **Secrets** permission (read and write):
the built-in token cannot write an Actions secret either.

To configure it, run:

```bash
make repo-settings-token-set
```

This token lets the CI apply neo's GitHub configuration (settings, rulesets,
access) as code. **neo** is the central, versioned home for AI coding-agent assets
(skills, hooks); the token's scope is **Administration read/write on this
repository only**.

`make repo-settings-token-set` opens a [pre-filled fine-grained PAT page](https://github.com/settings/personal-access-tokens/new?name=neo-repo-settings&description=CI%20token%20for%20the%20neo%20repository%2C%20the%20central%20versioned%20home%20for%20AI%20coding-agent%20assets%20such%20as%20skills%20and%20hooks.%20Used%20by%20the%20repo-settings%20GitHub%20Actions%20workflow%20to%20apply%20the%20repository%20configuration%20%28settings%2C%20rulesets%2C%20and%20access%29%20as%20code.%20Scope%3A%20Administration%20read%20and%20write%20on%20neo%20only.&target_name=gmocquet&expires_in=none&administration=write)
(token name, description, *No expiration*, and *Administration: Read and write*
are already set via URL parameters), waits for you to generate and copy the token,
then stores it as the `REPO_SETTINGS_TOKEN` secret (the value is prompted, never
passed as an argument). The only field left to fill is **Repository access → Only
select repositories → your repo** — GitHub has no URL parameter for repository
selection, so this restriction is the one manual step.

Once the secret is stored, finish with:

1. Confirm it: `make repo-settings-token-status`.
2. Preview what the CI will report: `make repo-settings-diff`.
3. Re-run the previously failing `repo-settings` check on your PR (or push again) —
   it passes now that the token is present.
4. Merge the PR: on the `main` branch the CI applies `repo-settings.json` to the repo.

Other helpers:

```bash
make repo-settings-token-status  # report whether the secret exists
make repo-settings-token-delete  # remove the secret
```

Generating the PAT is the only manual step (GitHub has no API to mint PATs); the
storage is scripted for reproducibility.

### Managed deploy keys

A deploy key, unlike a PAT, can be created through the API — so the one the
release workflow pushes with is generated, not set up by hand. The settings
file declares it **by name only**:

```json
"deploy_keys": [
  { "title": "neo-release", "read_only": false, "secret": "NEO_RELEASE_KEY" }
]
```

When the deploy key or its secret is missing, `apply` generates a key pair in a
temporary directory, registers the public half on the repository, pipes the
private half to the Actions secret on standard input, and removes the
directory. The private half is never printed, never passed as an argument and
never written to the repository: once stored it cannot be read back, by anyone.
The schema refuses any other field, so key material cannot be declared by
mistake.

| To                    | Do                                                                    |
| --------------------- | --------------------------------------------------------------------- |
| see whether it exists | `make repo-settings-diff` — a missing key or secret shows as drift     |
| renew it              | delete the secret or the deploy key; the next apply regenerates both   |
| regenerate it now     | start the `repo-settings` workflow by hand from the Actions tab        |

The workflow that applies the settings runs for `main` and by hand only, never
for a pull request, so a fork cannot reach the token.

## Roadmap

- **Cloud** — confirm on a real session of each product which user-level assets
  load, and fall back to per-repository installs where they do not
- **Own plugins** — `plugins/own/` is ready and empty
- **Hooks & guardrails** — two shipped; more reusable hooks around tool calls and
  agent lifecycle, and more safety policies, to come
- More helpers and AI features as they prove useful across projects

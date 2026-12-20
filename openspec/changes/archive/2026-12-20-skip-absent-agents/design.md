# Design

## Context

See proposal.md — Why. What shapes the approach:

- Three installers and one report each need to know whether an agent is there, and today each answers on its own: two never ask, one asks three different ways, the report a fourth.
- `make sync-add` runs the installers in a row, so whatever one of them creates is seen by the next. A rule based on something an installer creates must hold for all of them, or the first run changes the answer of the second.
- Codex may have no `codex` on the `PATH`: its desktop application embeds the program, at `Contents/Resources/codex-cli/bin/codex`, and uses the same `~/.codex` configuration.
- Cursor has no program the install drives: its plugins are copied.

## Goals / Non-Goals

**Goals:**

- One place states which agents exist, where each keeps its configuration and how each is driven.
- An install creates nothing for an absent agent, and withholds nothing from a present one.
- A machine where no agent has run yet can still be installed, by naming the agents.

**Non-Goals:**

- Removing what earlier releases created for absent agents.
- Serving a fourth agent; the list only becomes easy to extend.
- Detecting an agent installed in an unusual place beyond the two overridable locations.

## Decisions

**One sourced library, `scripts/agents.sh`, holds the rule.** It lists the agents, gives the configuration directory and the program of each, and answers "present?". The installers source it, like the guards source `hooks/hook-lib.sh`. Run directly, it prints the agents present or the program of one, which is how the Python report asks: the rule is written once. *Alternative considered:* the same rule in Python as well — two copies to keep in step.

**Present means the directory exists or the program is found.** The directory covers an agent that has run, whatever way it was installed; the program covers one that was installed and has not run yet, so its guards are in place before its first session. *Alternatives considered:* the directory alone — a `claude` just installed would get nothing; the program alone — Cursor has none, and a desktop application may hide its own.

**The program of Codex is looked for on the `PATH`, then in the desktop application.** `CODEX_APP`, defaulting to `/Applications/ChatGPT.app`, names the application; the default does not exist on Linux, so no branch on the operating system is needed. The suites point it at a throwaway directory, so their result does not depend on the machine.

**A given list replaces the detection instead of adding to it.** `NEO_AGENTS` names exactly the agents to serve. It is the one way to serve an agent the machine shows no sign of, and to leave out one it shows by mistake. *Alternative considered:* a list that only adds — it could not leave an agent out.

**`--agent` is read by `neo` and `bootstrap.sh`, and travels as `NEO_AGENTS`.** The options are taken out of the arguments, checked, and exported; `make`, the update script and the installers inherit the variable. No installer parses an option, and `NEO_AGENTS=... make sync-add` works the same. *Alternative considered:* a make variable — it would have to be threaded through every recipe.

**Nothing records the choice.** An agent that is named gets its directory created by the install, so the next plain update finds it by that directory. This is the same stance as the pinned release: the state of the machine is the configuration.

**Uninstall ignores presence.** It covers the three agents with what it can reach, so an agent removed from the machine can still be cleaned up. An install, for its part, removes nothing for an absent agent: a detection that misses an agent must not take its guards away.

**The suites control presence, never the machine.** Each overrides `HOME` and `CODEX_APP`, and either names the agents through `NEO_AGENTS` or restricts the `PATH` to stubs.

## Risks / Trade-offs

- [A machine where no agent has run and none is on the `PATH` gets nothing from a plain install] → the install command documented for a new machine and a cloud session names the agents; each skipped agent is reported in the output.
- [A directory left by an earlier release keeps an absent agent present] → deleting the directory settles it; the proposal lists it, and the README says so.
- [The embedded `codex` moves in a later release of the application] → Codex stays present through its directory, its plugins are reported as not installed, and `CODEX_APP` or a `codex` on the `PATH` restores them.
- [Presence depends on the `PATH` of the shell that runs the install] → the directory test covers an agent that has run; `--agent` covers the rest.

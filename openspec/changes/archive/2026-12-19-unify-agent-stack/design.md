# Design

## Context

See `proposal.md` for the motivation. The constraints that shaped the approach:

- The repository is public and its `main` branch is protected: every change goes through a pull request whose `pre-commit` check must pass, and an approval that a pull request author cannot give is required. The owner merges through the bypass their role has.
- Installs must be safe on a machine that already holds skills, hooks and plugins placed by other means.
- Scripts must run under bash 3.2, the macOS system shell, and on Linux.
- The three agents differ in where they read skills, how they declare hooks, what they name their shell tool, how a hook answers, and how plugins are installed.
- No migration was required: the repository was treated as new.

## Goals / Non-Goals

**Goals:**

- One repository state that installs identically for the three agents, on a computer and in a cloud session.
- Third-party assets usable as soon as the repository is cloned, at an exact revision, with their version visible.
- Updates of third-party assets with no manual step.
- Every script covered by a suite that only touches throwaway directories.

**Non-Goals:**

- Rewriting the own skills so they behave the same in every agent.
- Installing or updating in the background on a machine.
- Changing the protection of `main`.

## Decisions

**Two skill sets, installed as one union.** `skills/own` and `skills/external` make ownership readable in the tree, while the installer treats them as a single list. A name present in both is an error raised before any write, rather than one set silently shadowing the other. *Alternative considered:* one directory with a marker per skill — it would not make an external copy obviously off-limits to hand edits.

**Skills are symbolic links, everywhere.** A link keeps an install in step with the checkout: pulling is enough. No copy mode exists, including for cloud sessions; if an agent turns out to reject links, that is to be observed and decided then. *Alternative considered:* copying, which needs an ownership marker and a reinstall after every pull.

**Plugins go through each agent's own mechanism.** The repository is a marketplace for Claude Code and Codex, whose command-line tools add it and install from it. Cursor ignores a link that leaves its local plugins directory and its command-line tool cannot install, so the plugin is copied there with a marker file recording the commit, which is also what tells its own copies from foreign ones.

**External assets are vendored, not fetched at install.** The repository must be usable as it is, offline, and a pull request must show what an update brings. Size is accepted as the price. *Alternative considered:* committing only the lock file and fetching on install — smaller, but every machine would need Node and the network, and a review would see a hash instead of a diff.

**The `skills` command-line tool is run from `skills/external`.** It works relative to the current directory, so it writes its copies and its lock file there and nowhere else. A source is added without a tag: a tag would be recorded as the reference to follow and freeze the skill at it, while the lock file pins the commit anyway.

**A version is read, never assigned.** It comes from the asset's own files, or the release tag for a plugin. An asset that declares none is identified by its pinned commit, linked. No date is shown for it: the lock file holds none, and deriving one from this repository's history would make the generated report depend on how the repository was cloned, which the drift check could not tolerate.

**One plugin declaration, three generated marketplace files.** The agents' marketplace formats differ and a hand-kept copy per agent would drift. Generating them, and failing the test suites when a generated file differs from its source, keeps a single place to edit.

**One library absorbs the hook contract differences.** Both guards share the code that reads a tool call and emits a verdict, so a guard states its rule once. *Alternative considered:* one script per agent and guard — six scripts carrying two rules.

**Formatting checks skip vendored trees hook by hook.** A reformatted copy would no longer match its pinned revision. The exclusion is set on each formatting hook and not globally: a global exclusion also switches the secret scan off for a commit that touches nothing but vendored assets — precisely what an update produces. A suite guards this.

**The weekly update merges through a token, not through a rule change.** With a dedicated token the workflow opens the pull request as the repository owner, which lets the ordinary checks run, and merges with the bypass that role already has. Without the token it falls back to opening the pull request with the built-in token, starting the checks itself — such a pull request triggers none — and waiting. *Alternatives considered:* adding a bypass actor to the ruleset, which widens what can skip review for every workflow; a GitHub App, heavier for one repository.

**No background job on the machine.** `neo update` is called from the script the owner already runs to update the machine. A scheduled job would deploy automatically merged third-party code with nobody in the loop, and needs its own environment setup. *Alternative considered:* a daily launchd or cron job.

**`neo` is a front for the Makefile.** It resolves the repository through its own symbolic link and runs the make target of the same name, so no behavior exists in two places.

**Updates use an anonymous connection and only fast-forward.** The repository's remote may be an alias that another machine or an unattended run cannot use. Fast-forward only means an update can never create a merge on a machine; a checkout that is not clean and on `main` is left alone entirely.

**Suites are shell scripts over throwaway directories.** Each overrides `HOME` and the target variables, replaces agent command-line tools with stubs that record their calls, and disables commit signing in any repository it creates — otherwise a suite calls the signing agent of the machine it runs on. The real Claude Code and Codex tools were exercised by hand, in throwaway configuration directories.

## Risks / Trade-offs

- [Third-party code that runs on the machine is merged with no human review when the update token is set] → revisions are pinned, the vendored trees are scanned for secrets, the merge is refused if anything but vendored trees and generated files changed, the pull request remains as the trace, and nothing reaches a machine until `neo update` is run there. Leaving the token unset keeps every merge manual.
- [The repository grows with every new version of a large asset] → accepted; to be watched.
- [Cursor reads both skill directories and can import Claude Code's hooks] → skills may be listed twice and each guard may run twice. Harmless; the import can be turned off in Cursor.
- [A copy installed by other means is never replaced] → the repository's version is not the one in use until the owner removes the other copy. The versions command shows it.
- [A missing JSON processor makes the guards let everything through] → the bootstrap refuses to install without it.
- [The guards scan the session's working directory] → a compound command that changes directory before committing is scanned in the wrong place. Existing limitation, unchanged.
- [Formats of Codex and Cursor were taken from their documentation] → covered by suites, not by a run of those agents, except Codex plugins. A fix may be needed after a first real install.

## Open Questions

- Do Claude Code and Codex cloud sessions load user-level skills, hooks and plugins put in place by a setup script? If not, the fallback is to install into the working repository.
- Does Cursor accept symbolic links for skills, and how does it list a skill found in two directories?

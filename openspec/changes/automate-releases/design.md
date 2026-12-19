# Design

## Context

See `proposal.md` for the motivation. What shapes the approach:

- `main` is protected by a ruleset: a pull request, an approval its author cannot give, the `pre-commit` check, linear history, squash only. The owner's role may bypass it, through a pull request only. A workflow using the built-in token cannot push to `main`, and what that token pushes starts no workflow.
- Pull requests are squash-merged with the pull request title and an empty body. After the merge, the commits of the pull request no longer exist on `main`; GitHub still serves them through the pull request.
- The repository is public: its logs are public, and a pull request from a fork must never reach a secret.
- The repository configuration is already code: `.github/repo-settings/` holds the settings file, its schema and `repo_settings.py`, applied on `main` by the `repo-settings` workflow with the `REPO_SETTINGS_TOKEN` secret, a token limited to the Administration permission.
- The built-in token cannot write an Actions secret, whatever permissions a workflow asks for.

## Goals / Non-Goals

**Goals:**

- One pull request per change, one release per merged pull request, no manual step after the merge.
- A tag whose tree holds the pull request, its changelog section and the archived OpenSpec changes.
- A release key nobody creates, sees or stores by hand.
- Every rule that decides a version, a changelog section or a key covered by tests that need neither GitHub nor the network.

**Non-Goals:**

- Publishing a GitHub Release, building artifacts or pushing packages.
- Rewriting history to give the 29 earlier pull requests a version.
- Releasing several pull requests under one version.
- Checking that pull request titles or commits follow the conventional format: a commit outside it counts as a patch.

## Decisions

**The release commit is pushed directly to `main`, with a deploy key.** A release needs a commit after the merge, since the changelog and the archive must be inside the tag. Three ways were weighed. Adding them to the pull request before the merge keeps one commit per change but makes any two open pull requests conflict on the changelog. A second, automatic release pull request leaves the protection untouched but doubles every pull request. A direct push by the workflow is the simplest and keeps one pull request per change, at the cost of letting a deploy key bypass the ruleset — the option retained.

**A deploy key, because it is the only credential an automation can create.** A personal access token cannot be minted through the API; a deploy key can, with the Administration permission the existing token already has. A push made with it also starts the workflows of `main`, so the release commit is checked like any other.

**The key is generated on the runner and stored as a secret.** The settings tool generates an ed25519 pair in a temporary directory, registers the public half, pipes the private half to `gh secret set` on standard input, and removes the directory in every case. The settings file declares the title, the access level and the secret name, nothing else, and its schema refuses any other field. *Alternative considered:* a fresh key per release, deleted afterwards — nothing stored, but the administration token would then be used by every release instead of only when the key is missing.

**Provisioning is part of applying the settings.** `repo_settings.py apply` handles deploy keys next to rulesets and collaborators, so the key appears when the declaration reaches `main`. The release workflow runs the same apply when it finds the secret missing, then dispatches itself again rather than assume the new secret is visible to the same run. Both share one concurrency group, so two applies never generate two keys.

**A permission problem is found before anything changes.** Before generating, the tool reads the public key of the repository's secret store: a token without the Secrets permission fails there, with a message naming it. If storing the secret still fails, the deploy key registered a moment earlier is deleted, so a key never exists without its secret.

**Bypass actors are compared in a stable order.** GitHub returns them in its own order; the tool sorts them before comparing, so adding the deploy-key actor does not show as permanent drift.

**The commits of the pull request come from the API, not from `main`.** The squash commit carries only the title. The workflow asks GitHub for the pull request of the pushed commit, then for its commits, and hands them to `scripts/release.py`. *Alternative considered:* making the squash commit body list the commits — readable offline, but it changes what every commit on `main` looks like, and the title-only commit was asked for.

**Version rules live in one tested script.** `scripts/release.py` owns the increment (breaking, feature, anything else), the first version, the choice of the highest `vX.Y.Z` tag, the changelog insertion and the released-once check. The workflow only wires steps together. No versioning action is added: the rule is ten lines and must match the wording of the spec exactly.

**The changelog list comes from the Release Changelog Builder action.** It runs in commit mode over the range of the pull request — its base and head commits — with a configuration file that extracts the conventional type of each subject and groups by it. The script adds the heading (version, date, pull request title and number) and inserts the section under the file's header; writing a version that is already there replaces its section.

**One run releases one pull request.** Each push to `main` starts its own run for its own pull request. Runs are not serialized through a concurrency group, which would silently drop a queued run. Instead the commit and the tag are pushed atomically: if `main` moved, the push is refused whole, and the run dispatches a new attempt, which computes the version again. Attempts are counted and capped.

**A release is recorded in its commit.** The release commit message ends with a `Pull-Request: #N` line. The script refuses to release a pull request whose number it finds there, which makes a re-run or a manual run harmless; a commit that is itself a release has no pull request and is skipped.

**Completed changes are archived with the pinned CLI.** The script lists the open changes, and runs `bin/openspec archive` for those whose task count is fully complete, then validates the specs. The agent-driven archive of the OpenSpec skills cannot run in a workflow; the CLI merge is deterministic and still supported.

**Credentials are confined to two steps.** The checkout does not persist credentials. The changelog action and the archive run with a read-only token at most. The administration token is given to the provisioning job only. The key is written to a file of the runner's temporary directory in the publishing step and removed there; the host key of GitHub is taken from its API over TLS instead of trusted on first use.

**Further release-time operations have a marked place.** The steps between "the version is known" and "the release commit" each change the working tree and nothing else. A future operation, such as refreshing documentation, is one more step there.

## Risks / Trade-offs

- [A deploy key with write access can push anything to `main`] → there is one, its private half exists only in the secret store, it is used by one step of one workflow, and that workflow only runs for `main` or by hand. Deleting the secret or the key rotates it.
- [GitHub may refuse a deploy key as bypass actor on a personal repository] → the settings apply fails visibly on `main` and nothing is released; the alternative delivery through a release pull request stays possible and would be a new change.
- [The administration token gains the Secrets permission] → it can overwrite secrets, never read them. It already holds the stronger Administration permission.
- [Two merges close together] → the tag of the first pull request may also contain the code of the second, already on `main`. Each pull request still gets its own version and section.
- [The action's output format and its handling of a merged pull request's range are unverified] → the script only wraps its output, so a format surprise affects the list inside a section, not the version or the tag.
- [A failed archive blocks the release] → intended: publishing a release whose change is half archived would be worse. The run fails with the CLI's message and can be started again by hand.
- [Local clones are one commit behind after each merge] → `neo update` and a plain pull bring the release commit in; documented in `CONTRIBUTING.md`.

## Migration Plan

1. The owner adds the Secrets permission to the token behind `REPO_SETTINGS_TOKEN`.
2. The pull request is merged. The `repo-settings` workflow applies the new bypass actor and generates the key; the release workflow releases the pull request as `v0.0.1` and archives this change.
3. Rollback: remove the `deploy_keys` entry and the bypass actor from the settings file and delete `release.yml`. Tags and changelog sections already published stay valid.

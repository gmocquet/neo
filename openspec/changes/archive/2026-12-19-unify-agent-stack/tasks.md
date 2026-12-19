# Tasks

## 1. Own and external skill sets

- [x] 1.1 Move the nine own skills to `skills/own` and `pr-writer` to `skills/external`; verify a full install in a throwaway home links ten skills in both skill directories
- [x] 1.2 Extract the install loop into `skills/skills-link.sh` (union of both sets, pruning, no overwrite of foreign entries, duplicate names refused); verify `skills/skills-link-tests.sh` passes
- [x] 1.3 Align the `create-review-about-codebase` skill name with its directory; verify the name check of the skills suite passes
- [x] 1.4 Add `make test` and a `tests` workflow on Linux and macOS, with a pinned, checksum-verified gitleaks installer for the runners; verify both jobs pass on the pull request
- [x] 1.5 Document the two sets and the install rules in the README and `AGENTS.md`; verify the documented commands run as written

## 2. Guard hooks for Codex and Cursor

- [x] 2.1 Extend `hooks/hooks-config.sh` to the Codex and Cursor hook files, in each agent's layout, preserving foreign entries; verify `hooks/hooks-config-tests.sh` passes
- [x] 2.2 Share the tool-call reading and the verdict in `hooks/hook-lib.sh`, with a JSON verdict for Cursor; verify both guard suites pass, including the Cursor cases
- [x] 2.3 Document the three target files, the Codex trust step and Cursor's hook import in the README; verify a full install in a throwaway home writes the three files

## 3. Vendored skills and their versions

- [x] 3.1 Vendor Archify 3.4.0, Archify PR and the upstream `pr-writer` with the `skills` CLI run from `skills/external`; verify the CLI's own check reports no drift and Archify's self-check passes from the vendored copy
- [x] 3.2 Add `scripts/externals.py` to generate `EXTERNALS.md` and check it against the vendored copies; verify `scripts/externals-tests.sh` passes and fails on a hand-edited report
- [x] 3.3 Add `make versions`; verify it reports a linked skill as in order and a copy installed by other means as outside the repository
- [x] 3.4 Keep the formatting checks off the vendored trees while the secret scan still covers them, including on a commit touching nothing else; verify `scripts/pre-commit-config-tests.sh` passes
- [x] 3.5 Document adding, updating and reading the versions of external assets in the README; verify the documented commands run as written

## 4. Plugins

- [x] 4.1 Add `plugins/plugins.json` and generate the three marketplace files from it; verify Claude Code validates the generated marketplace and the drift check fails on a hand-edited one
- [x] 4.2 Vendor a plugin at the newest stable release of its tag series, at the commit the tag resolves to; verify the unit tests against a throwaway upstream repository pass
- [x] 4.3 Add `plugins/plugins-config.sh` (agent command-line tools, marked Cursor copy, foreign copies untouched, unsafe names refused); verify `plugins/plugins-config-tests.sh` passes
- [x] 4.4 Vendor Postman 0.11.2 as the first plugin; verify it installs, lists at the expected version and uninstalls through the real Claude Code and Codex tools in throwaway configuration directories
- [x] 4.5 Report plugins in `EXTERNALS.md` and `make versions`, and document plugin installation in the README; verify the report lists the release and each manifest version

## 5. Weekly update

- [x] 5.1 Add `make externals-update` and the `changes` description of an update; verify it runs against the real sources and reports no change when there is none
- [x] 5.2 Add the `external-update` workflow, with the token-gated merge and its safeguards, and make `pre-commit` and `tests` dispatchable; verify the workflow passes actionlint
- [x] 5.3 Add the targets that set and delete the update token, and document both modes in the README; verify the documented commands exist in `make help`

## 6. Machine setup

- [x] 6.1 Add `scripts/update.sh` and `make update` (anonymous fetch, fast-forward only, untouched when not clean and on `main`); verify `scripts/update-tests.sh` passes
- [x] 6.2 Add `bin/neo` and its link into `~/bin`; verify `bin/neo-tests.sh` passes and the command works through its link in a throwaway home
- [x] 6.3 Add `bootstrap.sh`; verify `scripts/bootstrap-tests.sh` passes
- [x] 6.4 Bring the README and `AGENTS.md` in line with the three agents, the install command, the `neo` command and cloud sessions; verify a full install and uninstall in a throwaway home leaves nothing behind

## 7. Integration

- [x] 7.1 Run every suite under bash 3.2 and under a recent bash; verify all pass
- [x] 7.2 Install the skills for real on the development machine from the merged `main`; verify every link resolves and the live guards still answer

## Workflow follow-up

- Create the update token with `make externals-token-set` to turn the automatic merge on, or leave it unset to keep merges manual.
- Check the first pull request the `external-update` workflow opens, its checks and its merge, first without the token: its only run so far found nothing to update.
- On each machine, run the bootstrap command, then add `neo update` to the script that updates the machine.
- In Codex, review and trust the hooks with `/hooks`. In each agent, sign in to Postman.
- Remove the copies of Archify installed by other means to switch to the repository's.
- Start one cloud session per product and confirm which user-level assets load; fall back to the working repository where they do not.

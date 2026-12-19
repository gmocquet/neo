# Tasks

## 1. Deploy-key provisioning in the settings tool

- [x] 1.1 Add a `deploy_keys` section to the settings schema (title, access level, secret name, no other field) and declare the `neo-release` key in the settings file; verify a test accepts the declaration and rejects one carrying key material or a secret name starting with `GITHUB_`
- [x] 1.2 Generate a key pair in `repo_settings.py apply` when the deploy key or its secret is missing, and change nothing when both exist; verify unit tests cover neither, both, only the key and only the secret, with `gh` and `ssh-keygen` replaced by stubs
- [x] 1.3 Check that the token can reach the secret store before generating, and delete the freshly registered deploy key when storing the secret fails; verify a test shows the message naming the Secrets permission and no deploy key left behind
- [x] 1.4 Pass the private key to `gh secret set` on standard input and remove the temporary directory in every case; verify tests find no key material in the command's output or arguments and no temporary file after success and after failure
- [x] 1.5 Report deploy keys in `diff` and `export` by title, access level and secret presence, and compare bypass actors in a stable order; verify unit tests for a missing secret, an export and two orderings of the same actors
- [x] 1.6 Add deploy keys as a bypass actor of the `main` ruleset in the settings file; verify `make repo-settings-validate` passes and a test fails unless squash is the only merge method, the commit title is the pull request title and the commit body is blank
- [x] 1.7 Give the `repo-settings` workflow a manual trigger and a concurrency group, keeping it off pull requests; verify the workflow passes actionlint and a test reads its triggers
- [x] 1.8 Add the settings tool's suite to `make test` and describe declared deploy keys in the README section on repository settings; verify `make test` runs the suite and the documented commands exist

## 2. Version, changelog and archive rules

- [x] 2.1 Add `scripts/release.py` with the increment rule read from commit messages; verify unit tests for fixes only, a feature among fixes, a breaking subject, a breaking footer and a commit outside the conventional format
- [x] 2.2 Compute the next version from the highest `vX.Y.Z` tag, with `v0.0.1` when there is none and other tags ignored; verify unit tests for each case
- [x] 2.3 Add `CHANGELOG.md` with its header, and insert a release section above the earlier ones; verify unit tests for a first section, a following one and the same version written twice
- [x] 2.4 Record the pull request number in the release commit and refuse to release a pull request already recorded; verify a test on a throwaway repository, with commit signing disabled
- [x] 2.5 Archive the open changes whose tasks are all complete with the pinned OpenSpec CLI and stop on a failed archive; verify unit tests for a completed change, a change in progress and a failing archive, with the CLI replaced by a stub
- [x] 2.6 Add `.github/release-changelog.json`, grouping commits by conventional type; verify a test reads it and finds a category for every commit type listed in `AGENTS.md`

## 3. Release workflow

- [x] 3.1 Add `.github/workflows/release.yml`: find the pull request of the pushed commit, compute the version, build the changelog section with the pinned action, archive, commit, tag, then push commit and tag atomically with the release key; verify it passes actionlint and a test reads it to check the tag step comes after the commit step
- [x] 3.2 Provision the key through the settings apply when its secret is missing, then dispatch the workflow again; stop with a message when provisioning is impossible; verify a test reads the workflow to check the changelog and archive steps receive neither the key nor the administration token
- [x] 3.3 Dispatch a new, counted attempt when the push is refused, and end successfully for a release commit, a commit without pull request and a pull request already released; verify unit tests of the script's decisions for each of these cases

## 4. Documentation

- [x] 4.1 Add `CONTRIBUTING.md`: branch, conventional commits, pull request, squash merge, release, version rule, changelog, OpenSpec flow and its archive at release, release key and its renewal; verify every command it names exists
- [x] 4.2 Point the README and `AGENTS.md` to `CONTRIBUTING.md` and add `CHANGELOG.md` to the files never edited by hand; verify the links resolve

## 5. Integration

- [x] 5.1 Run every suite under bash 3.2 and under a recent bash, and the pre-commit checks on the whole tree; verify all pass
- [x] 5.2 Push the branch and read the drift reported by the `repo-settings` workflow; verify that what this change introduces is the bypass actor and the deploy key, and nothing else (the `has_downloads` drift it also shows predates this change)

## Workflow follow-up

- The owner adds the Secrets permission to the token behind `REPO_SETTINGS_TOKEN`, before the merge.
- After the merge, check that the settings apply accepted deploy keys as a bypass actor, and that the `neo-release` deploy key and the `NEO_RELEASE_KEY` secret exist.
- Check the first release: a `chore(release): v0.0.1` commit, the `v0.0.1` tag on it, the changelog section, and this change moved to the archive by the release itself.
- Search the logs of both workflows for the private key: nothing must appear.
- Check that the release commit did not start a second release.
- Merge a following pull request and check it is released as `v0.0.2`.
- If GitHub refuses deploy keys as a bypass actor on this repository, open a new change for another way to publish the release commit.
- Align `has_downloads` in the settings file with the live repository: GitHub reports it as false whatever is declared, so it shows as drift.

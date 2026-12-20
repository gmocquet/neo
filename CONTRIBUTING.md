# Contributing

How a change goes from a branch to a published release. Everything after the
merge is automatic.

## The flow at a glance

| Step | Who | What |
| ---- | --- | ---- |
| 1 | you | Branch from an up-to-date `main` |
| 2 | you | If the behavior changes, open an OpenSpec change: propose, then apply |
| 3 | you | Commit with [conventional commits](#commits-and-the-version-they-produce) |
| 4 | you | Open one pull request per concern, titled like a conventional commit |
| 5 | CI | `pre-commit` and `tests`, on Linux and macOS |
| 6 | you | Merge — squash is the only method |
| 7 | CI | [Release](#what-a-release-does): version, changelog, archive, commit, tag |
| 8 | each machine | `neo update` installs the latest release, or stays on the one it is pinned to |

Before pushing, `make test` runs every suite and `make specs-validate` checks
the specs; both also run in CI.

## Commits and the version they produce

Commit messages follow `<type>(<scope>): <subject>`, with the types `feat`,
`fix`, `docs`, `style`, `refactor`, `test` and `chore`. They are not only a
convention: the release reads **every commit of the pull request**, one by one,
and the strongest one decides the next version.

| In a commit of the pull request | Next version | Example |
| ------------------------------- | ------------ | ------- |
| `!` after the type, or a `BREAKING CHANGE:` footer | major | `v0.3.1` → `v1.0.0` |
| `feat` | minor | `v0.3.1` → `v0.4.0` |
| anything else, including a commit outside the format | patch | `v0.3.1` → `v0.3.2` |

The pull request title plays no part in the version: a pull request titled
`docs: ...` that holds a `feat` commit is a minor release. The very first
release is `v0.0.1`, whatever its commits.

## Pull requests

- **One concern per pull request.** Each merged pull request becomes one
  release with its own version and changelog section.
- **Squash is the only merge method.** The whole pull request becomes a single
  commit on `main`, whose message is the pull request title followed by its
  number, for example `feat(neo): add a command (#30)`, with an empty body. The
  commits of the pull request stay readable on GitHub, which is where the
  release takes them from.
- **`main` is protected.** A pull request needs the `pre-commit` check, and an
  approval its author cannot give; the repository owner merges through the
  bypass their role has.

## What a release does

The `release` workflow starts when a pull request is merged. In order:

1. It finds the pull request of the merged commit and reads all its commits.
2. It computes the next version. Nothing is written yet and no tag exists.
3. It archives the OpenSpec changes whose tasks are all complete. This part is
   a workflow of its own, `workflow-openspec-archive.yml`, which the release
   calls and gives no secret: OpenSpec runs where no credential exists, and
   hands its result back as a patch.
4. It writes a section at the top of [CHANGELOG.md](CHANGELOG.md): the version,
   the date, the pull request, and its commits grouped by type by the
   [Release Changelog Builder](https://github.com/mikepenz/release-changelog-builder-action)
   action.
5. It commits that on `main` as `[skip ci] chore(release): vX.Y.Z`. The
   marker keeps the workflows of `main` from running on that commit, which only
   holds what the release generated.
6. It creates the annotated tag `vX.Y.Z` on that commit, with the changelog
   section as its message.
7. It pushes the commit and the tag together.

The tag therefore contains the changes of the pull request, its changelog
section and the archived changes. A future release-time operation, such as
refreshing generated documentation, would be added after step 4.

After a merge, `main` gains the release commit a minute or so later, so a local
`main` is one commit behind: `git pull`, or `neo update` on a machine that only
uses neo. `neo update` installs the latest release, never a commit that is not
released yet, and `neo version` prints the release a checkout is on.

`CHANGELOG.md` is written by the workflow. Do not edit it by hand.

## OpenSpec changes and their archive

A change of behavior is specified before it is built: see the README for the
workflow and the `openspec-*` skills. For the release, one rule matters:

- A change whose tasks are **all checked** in `tasks.md` is archived by the
  release that follows its merge, and its spec deltas are folded into
  `openspec/specs/`.
- A change with a task left unchecked stays open, release after release, until
  the pull request that completes it.

So tick each task when it is really done, and keep what can only be checked
after the merge under a `## Workflow follow-up` heading as plain bullets, which
are not counted as tasks. There is no archive step to run by hand.

## The release key

`main` is protected, so the release commit is pushed with a deploy key that the
ruleset lets through. Nobody creates or sees that key:

- It is declared, by name only, in `.github/repo-settings/repo-settings.json`.
- When the deploy key or its secret is missing, it is generated on a GitHub
  runner: the public half becomes the `neo-release` deploy key, the private
  half goes straight into the `NEO_RELEASE_KEY` Actions secret.
- The private half is never printed, never stored in the repository, and cannot
  be read back from the secret, by anyone.

This needs the `REPO_SETTINGS_TOKEN` secret to hold a token with the
**Administration** and **Secrets** permissions on this repository; the built-in
Actions token can write neither a deploy key nor a secret. To renew the key,
delete the secret or the deploy key: the next release generates both again.

## When a release does not happen

| Situation | What the workflow does | What to do |
| --------- | ---------------------- | ---------- |
| The commit does not come from a pull request | Ends successfully, releases nothing | Nothing |
| The pull request is already released | Ends successfully, releases nothing | Nothing |
| The release key is missing | Generates it, then starts again by itself | Nothing |
| The token cannot write secrets | Fails, naming the missing permission | Add the Secrets permission to the token, then run the workflow by hand |
| `main` moved before the push | Publishes nothing and starts again, up to four attempts | Nothing |
| Archiving a change fails | Fails before publishing anything | Fix the change in a pull request, or run the workflow by hand once fixed |

To run it by hand: *Actions → release → Run workflow*, optionally with the
number of the pull request to release. Running it for a pull request that is
already released does nothing.

## Undoing a release

A release is never rewritten: tags are not moved or deleted. To undo a change,
merge a pull request that reverts it. That pull request is released like any
other, with the next version.

A machine does not have to wait for that: `neo update vX.Y.Z` puts it back on
an earlier release at once, and keeps it there until `neo update latest`.

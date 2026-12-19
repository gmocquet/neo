#!/usr/bin/env bash
# Bring this checkout to the latest main, then reinstall everything.
#
# Usage: update.sh        (also: make update, neo update)
#
# The branch is fetched over HTTPS — anonymous read, no credentials — rather
# than through `origin`, which may be an SSH alias that another machine or an
# unattended run cannot use. NEO_REMOTE_URL overrides the address (used by the
# tests).
#
# The release tags (vX.Y.Z) come along, so `neo version` can tell which release
# the checkout is on; only the branch is merged.
#
# A checkout that is on another branch or carries local changes is left exactly
# as it is: nothing is pulled and nothing is reinstalled. Only a fast-forward is
# ever applied, so a checkout that diverged from main fails instead of merging.

set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
REMOTE=${NEO_REMOTE_URL:-https://github.com/gmocquet/neo.git}
BRANCH=main

# Everything runs inside main() so the shell has read this file in full before
# the pull replaces it.
main() {
  local current before after target
  cd "$REPO_ROOT"
  current=$(git rev-parse --abbrev-ref HEAD)
  if [[ "$current" != "$BRANCH" ]]; then
    echo "SKIP    $REPO_ROOT is on '$current', not '$BRANCH' — nothing updated"
    return 0
  fi
  if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
    echo "SKIP    $REPO_ROOT has local changes — nothing updated"
    return 0
  fi
  before=$(git rev-parse --short HEAD)
  git fetch --quiet "$REMOTE" "$BRANCH"
  target=$(git rev-parse FETCH_HEAD)
  # Fetched apart from the branch: fetched together, every tag would be offered
  # to the merge below, which could then land on a commit that is not on main.
  if ! git fetch --quiet "$REMOTE" 'refs/tags/v*:refs/tags/v*'; then
    echo "NOTE    the release tags could not be fetched; the update goes on without them"
  fi
  git merge --quiet --ff-only "$target"
  after=$(git rev-parse --short HEAD)
  if [[ "$before" == "$after" ]]; then
    echo "CURRENT $REPO_ROOT is already at $after"
  else
    echo "UPDATE  $REPO_ROOT $before -> $after"
  fi
  make --no-print-directory -C "$REPO_ROOT" sync-add
}

main "$@"; exit $?

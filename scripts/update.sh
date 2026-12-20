#!/usr/bin/env bash
# Bring this checkout to a release, then reinstall everything.
#
# Usage: update.sh              the latest release of main
#        update.sh vX.Y.Z       that release, and stay on it
#        update.sh latest       follow the latest release again
#        (also: make update [VERSION=...], neo update [...])
#
# A release is a commit tagged vX.Y.Z. Without any, the tip of main is used.
#
# Asking for a version pins the checkout: it is left detached on that tag, and
# later updates without a version keep it there. The pin is that state of the
# checkout and nothing else — there is no configuration to keep in step. Going
# back to an older release only happens when that version is asked for.
#
# main and the tags are fetched over HTTPS — anonymous read, no credentials —
# rather than through `origin`, which may be an SSH alias that another machine
# or an unattended run cannot use. NEO_REMOTE_URL overrides the address (used
# by the tests).
#
# A checkout that is on another branch, detached anywhere but on a release, or
# that carries local changes is left exactly as it is: nothing is pulled and
# nothing is reinstalled. Only a fast-forward is ever applied on main, so a
# checkout that holds commits main does not have fails instead of merging.

set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
REMOTE=${NEO_REMOTE_URL:-https://github.com/gmocquet/neo.git}
BRANCH=main
RELEASE_TAGS='v[0-9]*.[0-9]*.[0-9]*'
VERSION_FORM='^v[0-9]+\.[0-9]+\.[0-9]+$'

left_alone() { # $1 = what was asked for, $2 = why; an explicit request that cannot be honoured fails
  echo "SKIP    $REPO_ROOT $2 — nothing updated"
  [[ -z "$1" ]]
}

# Everything runs inside main() so the shell has read this file in full before
# the pull replaces it.
main() {
  local wanted=${1:-} current pinned="" before after tip release target on_branch
  cd "$REPO_ROOT"
  if [[ -n "$wanted" && "$wanted" != latest && ! "$wanted" =~ $VERSION_FORM ]]; then
    echo "ERROR   '$wanted' is neither 'latest' nor a version of the form vX.Y.Z — nothing updated" >&2
    return 2
  fi
  current=$(git rev-parse --abbrev-ref HEAD)
  if [[ "$current" == HEAD ]]; then
    pinned=$(git describe --tags --exact-match --match "$RELEASE_TAGS" HEAD 2>/dev/null || true)
  fi
  if [[ "$current" != "$BRANCH" && -z "$pinned" ]]; then
    left_alone "$wanted" "is on '$current', neither '$BRANCH' nor a release"
    return
  fi
  if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
    left_alone "$wanted" "has local changes"
    return
  fi

  if [[ -n "$pinned" && -z "$wanted" ]]; then
    echo "PINNED  $REPO_ROOT stays on $pinned — 'neo update latest' follows the releases again"
    make --no-print-directory -C "$REPO_ROOT" sync-add
    return
  fi

  before=$(git rev-parse --short HEAD)
  git fetch --quiet "$REMOTE" "$BRANCH"
  tip=$(git rev-parse FETCH_HEAD)
  # Fetched apart from the branch: fetched together, every tag would be offered
  # as something to merge.
  if ! git fetch --quiet "$REMOTE" 'refs/tags/v*:refs/tags/v*'; then
    echo "NOTE    the release tags could not be fetched; the update goes on without them"
  fi

  if [[ -n "$wanted" && "$wanted" != latest ]]; then
    if ! target=$(git rev-parse --quiet --verify "refs/tags/$wanted^{commit}"); then
      echo "ERROR   there is no release $wanted — nothing updated" >&2
      return 1
    fi
    git checkout --quiet --detach "$target"
    after=$(git rev-parse --short HEAD)
    echo "PIN     $REPO_ROOT $before -> $after ($wanted) — 'neo update latest' follows the releases again"
  else
    # The latest release is the nearest tag below the tip of main, so a tag on
    # another branch never counts.
    release=$(git describe --tags --abbrev=0 --match "$RELEASE_TAGS" "$tip" 2>/dev/null || true)
    target=$tip
    [[ -z "$release" ]] || target=$(git rev-parse "$release^{commit}")
    # What will sit on main once the pin is lifted: the branch as the checkout
    # holds it, or nothing yet when it was cloned at a tag.
    on_branch=HEAD
    if [[ -n "$pinned" ]]; then
      on_branch=$(git rev-parse --quiet --verify "refs/heads/$BRANCH" || true)
    fi
    if [[ -n "$on_branch" ]] && ! git merge-base --is-ancestor "$on_branch" "$tip"; then
      echo "ERROR   $REPO_ROOT holds commits that $BRANCH does not — nothing updated" >&2
      return 1
    fi
    if [[ -n "$pinned" && -n "$on_branch" ]]; then
      git checkout --quiet "$BRANCH"
    elif [[ -n "$pinned" ]]; then
      git checkout --quiet -b "$BRANCH" "$target"
    fi
    git merge --quiet --ff-only "$target"
    after=$(git rev-parse --short HEAD)
    if [[ "$before" == "$after" ]]; then
      echo "CURRENT $REPO_ROOT is already at $after${release:+ ($release)}"
    else
      echo "UPDATE  $REPO_ROOT $before -> $after${release:+ ($release)}"
    fi
  fi
  make --no-print-directory -C "$REPO_ROOT" sync-add
}

main "$@"; exit $?

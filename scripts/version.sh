#!/usr/bin/env bash
# Print the release this checkout is on.
#
# Usage: version.sh        (also: make version, neo version)
#
# The release is the latest vX.Y.Z tag the checkout holds. When commits were
# made after it, their number follows, as in "v0.3.1 (+2 commits)". A checkout
# without any release tag says so and still succeeds.

set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

if ! described=$(git -C "$REPO_ROOT" describe --tags --long --match 'v[0-9]*.[0-9]*.[0-9]*' 2>/dev/null); then
  echo "no release yet"
  exit 0
fi

# described is <tag>-<commits after it>-g<commit>
release=${described%-*-g*}
after=${described%-g*}
after=${after##*-}
case "$after" in
  0) echo "$release" ;;
  1) echo "$release (+1 commit)" ;;
  *) echo "$release (+$after commits)" ;;
esac

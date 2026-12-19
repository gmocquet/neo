#!/usr/bin/env bash
# Test suite for the OpenSpec specs. Run: bash specs-tests.sh
# Runs the pinned OpenSpec CLI on the repository's specs, under a throwaway
# HOME so it records nothing on the machine. Needs Node.js and, the first time,
# the network to fetch the pinned CLI.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
OPENSPEC="$REPO_ROOT/bin/openspec"
TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT
# Keep the download cache of the real home: only what OpenSpec writes is thrown away.
export npm_config_cache=${npm_config_cache:-$HOME/.npm}
export HOME="$TMP_ROOT/home"
mkdir -p "$HOME"
cd "$REPO_ROOT" || exit 1

PASS=0
FAIL=0

check() { # $1 = test name, $2... = command that must succeed
  local name=$1
  shift
  if "$@" >"$TMP_ROOT/output" 2>&1; then
    echo "PASS  $name"
    PASS=$((PASS + 1))
  else
    echo "FAIL  $name — command: $*"
    sed 's/^/      /' "$TMP_ROOT/output"
    FAIL=$((FAIL + 1))
  fi
}

runs_the_pinned_version() {
  local pinned
  pinned=$(sed -n 's/^OPENSPEC_VERSION=//p' "$OPENSPEC")
  [[ -n "$pinned" && "$("$OPENSPEC" --version)" == "$pinned" ]]
}

check "the wrapper runs the pinned OpenSpec version"       runs_the_pinned_version
check "every spec and change is valid in strict mode"      "$OPENSPEC" validate --all --strict

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

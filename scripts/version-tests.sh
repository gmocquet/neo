#!/usr/bin/env bash
# Test suite for version.sh. Run: bash version-tests.sh
# Works on a throwaway repository holding a copy of the script; the real
# repository and its tags are never read.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TMP_ROOT=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home"

PASS=0
FAIL=0

repo() { # git with a fixed identity and no signing: the machine's own settings must not apply
  git -C "$TMP_ROOT/repo" -c user.name=test -c user.email=test@test.local \
    -c commit.gpgsign=false -c tag.gpgsign=false "$@"
}

commit() { # $1 = message
  repo commit -q --allow-empty -m "$1"
}

prints() { # $1 = test name, $2 = expected output
  local actual
  actual=$(bash "$TMP_ROOT/repo/scripts/version.sh" 2>&1)
  if [[ $? -eq 0 && "$actual" == "$2" ]]; then
    echo "PASS  $1"
    PASS=$((PASS + 1))
  else
    echo "FAIL  $1 — expected '$2', got '$actual'"
    FAIL=$((FAIL + 1))
  fi
}

mkdir -p "$TMP_ROOT/repo/scripts"
cp "$SCRIPT_DIR/version.sh" "$TMP_ROOT/repo/scripts/version.sh"
repo init -q -b main
commit "feat: first"

prints "a checkout without release says so and succeeds" "no release yet"

repo tag nightly
repo tag v9
prints "a tag that is not a version is not a release"     "no release yet"

repo tag v0.0.1
prints "a checkout exactly on a release prints it"        "v0.0.1"

commit "fix: one more"
prints "one commit after the release is counted"          "v0.0.1 (+1 commit)"

commit "fix: and another"
prints "commits after the release are counted"            "v0.0.1 (+2 commits)"

repo tag -a v0.1.0 -m "an annotated release"
prints "the latest release wins, annotated or not"        "v0.1.0"

repo checkout -q --detach v0.1.0
prints "a checkout pinned to a release says so"            "v0.1.0 (pinned)"

repo checkout -q --detach main~1
prints "a detached checkout off a release is not pinned"   "v0.0.1 (+1 commit)"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

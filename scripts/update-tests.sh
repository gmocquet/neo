#!/usr/bin/env bash
# Test suite for update.sh. Run: bash update-tests.sh
# Each case builds a throwaway upstream repository and a clone of it holding a
# copy of update.sh and a Makefile whose sync-add only writes a log line; the
# real repository, the network and the real agent directories are never touched.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
UPDATER="$SCRIPT_DIR/update.sh"
TMP_ROOT=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home"

PASS=0
FAIL=0

check() { # $1 = test name, $2... = command that must succeed
  local name=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS  $name"
    PASS=$((PASS + 1))
  else
    echo "FAIL  $name — command: $*"
    FAIL=$((FAIL + 1))
  fi
}

repo() { # git with a fixed identity and no signing: the machine's own settings must not apply
  git -c user.name=test -c user.email=test@test.local -c commit.gpgsign=false -c tag.gpgsign=false "$@"
}

publish() { # $1 = file to add or change upstream, $2 = its content
  printf '%s\n' "$2" > "$UPSTREAM/$1"
  repo -C "$UPSTREAM" add -A
  repo -C "$UPSTREAM" commit -q -m "change $1"
}

new_case() { # $1 = case name; sets UPSTREAM and CHECKOUT, the clone being one commit behind nothing
  UPSTREAM="$TMP_ROOT/$1/upstream"
  CHECKOUT="$TMP_ROOT/$1/checkout"
  mkdir -p "$UPSTREAM/scripts"
  cp "$UPDATER" "$UPSTREAM/scripts/update.sh"
  printf 'sync-add:\n\t@echo synced >> sync.log\n' > "$UPSTREAM/Makefile"
  repo -C "$UPSTREAM" init -q -b main
  publish notes.txt "first"
  repo clone -q "$UPSTREAM" "$CHECKOUT"
}

update() { # runs the checkout's own copy of update.sh; sets UPDATE_EXIT
  NEO_REMOTE_URL="$UPSTREAM" bash "$CHECKOUT/scripts/update.sh" >"$TMP_ROOT/out" 2>&1
  UPDATE_EXIT=$?
}

syncs() { # prints how many times sync-add ran in the checkout
  [[ -f "$CHECKOUT/sync.log" ]] && wc -l < "$CHECKOUT/sync.log" | tr -d ' ' || echo 0
}

head_of() { # $1 = repository
  git -C "$1" rev-parse HEAD
}

# 1. a checkout behind main is fast-forwarded, then everything is reinstalled
new_case behind
publish notes.txt "second"
update
check "a checkout behind main is fast-forwarded"  test "$(head_of "$CHECKOUT")" = "$(head_of "$UPSTREAM")"
check "the update reinstalls everything"          test "$(syncs)" = 1
check "the update reports the move"               grep -q '^UPDATE ' "$TMP_ROOT/out"

# 2. an up-to-date checkout is still reinstalled
update
check "an up-to-date checkout says so"            grep -q '^CURRENT ' "$TMP_ROOT/out"
check "an up-to-date checkout is reinstalled"     test "$(syncs)" = 2

# 3. another branch is left exactly as it is
new_case branch
repo -C "$CHECKOUT" checkout -q -b feature
publish notes.txt "second"
BEFORE=$(head_of "$CHECKOUT")
update
check "another branch is not updated"             test "$UPDATE_EXIT" = 0 -a "$(head_of "$CHECKOUT")" = "$BEFORE"
check "another branch is not reinstalled"         test "$(syncs)" = 0

# 4. local changes are left exactly as they are
new_case dirty
echo "work in progress" >> "$CHECKOUT/notes.txt"
publish other.txt "second"
update
check "local changes block the update"            test "$UPDATE_EXIT" = 0 -a ! -e "$CHECKOUT/other.txt"
check "local changes are kept"                    grep -q "work in progress" "$CHECKOUT/notes.txt"
check "local changes block the reinstall"         test "$(syncs)" = 0

# 5. untracked files do not block
new_case untracked
echo "scratch" > "$CHECKOUT/scratch.txt"
publish other.txt "second"
update
check "untracked files do not block the update"   test -f "$CHECKOUT/other.txt" -a "$(syncs)" = 1

# 6. a checkout that diverged fails instead of merging
new_case diverged
echo "local" > "$CHECKOUT/local.txt"
repo -C "$CHECKOUT" add -A
repo -C "$CHECKOUT" commit -q -m "local commit"
publish other.txt "second"
BEFORE=$(head_of "$CHECKOUT")
update
check "a diverged checkout fails"                 test "$UPDATE_EXIT" != 0
check "a diverged checkout is not merged"         test "$(head_of "$CHECKOUT")" = "$BEFORE" -a "$(syncs)" = 0

# 8. the release tags come along, and only the main branch is merged
new_case tags
repo -C "$UPSTREAM" tag v0.0.1
publish notes.txt "second"
repo -C "$UPSTREAM" tag -a v0.0.2 -m "second release"
repo -C "$UPSTREAM" checkout -q -b side
publish side.txt "not on main"
repo -C "$UPSTREAM" tag v9.9.9
repo -C "$UPSTREAM" checkout -q main
update
check "the update brings the release tags"         test "$(git -C "$CHECKOUT" tag --list 'v0.*' | tr '\n' ' ')" = "v0.0.1 v0.0.2 "
check "only the main branch is merged"             test "$(head_of "$CHECKOUT")" = "$(head_of "$UPSTREAM")" -a ! -e "$CHECKOUT/side.txt"
check "a remote without release still updates"     test "$UPDATE_EXIT" = 0

# 7. the update survives replacing its own script
new_case selfupdate
printf '\necho "from the new version"\n' >> "$UPSTREAM/scripts/update.sh"
publish notes.txt "second"
update
check "the update survives replacing itself"      test "$UPDATE_EXIT" = 0 -a "$(syncs)" = 1
check "the old version runs to its end only"      test -z "$(grep 'from the new version' "$TMP_ROOT/out")"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

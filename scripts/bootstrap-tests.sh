#!/usr/bin/env bash
# Test suite for bootstrap.sh. Run: bash bootstrap-tests.sh
# `make`, `gitleaks` and `curl` are stubs on a minimal PATH: nothing is
# downloaded and nothing is installed. The `make` stub also records the agents
# it is given.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
BOOTSTRAP="$REPO_ROOT/bootstrap.sh"
TMP_ROOT=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home"
export CALL="$TMP_ROOT/call"
unset NEO_AGENTS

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

tools() { # $1 = directory, $2... = real commands to expose there
  local dir=$1 tool
  shift
  mkdir -p "$dir"
  for tool in "$@"; do
    ln -s "$(command -v "$tool")" "$dir/$tool"
  done
}

stub() { # $1 = directory, $2 = command name, $3 = script body
  mkdir -p "$1"
  printf '#!/usr/bin/env bash\n%s\n' "$3" > "$1/$2"
  chmod +x "$1/$2"
}

bootstrap() { # $1 = PATH, $2... = arguments; sets BOOTSTRAP_EXIT
  local path=$1
  shift
  : > "$CALL"
  : > "$CALL.agents"
  PATH="$path" bash "$BOOTSTRAP" "$@" >/dev/null 2>"$TMP_ROOT/stderr"
  BOOTSTRAP_EXIT=$?
}

BASE="$TMP_ROOT/base"
tools "$BASE" bash git dirname uname mktemp rm
STUBS="$TMP_ROOT/stubs"
stub "$STUBS" make 'echo "$*" >> "$CALL"; echo "${NEO_AGENTS:-}" > "$CALL.agents"'
GITLEAKS="$TMP_ROOT/gitleaks"
stub "$GITLEAKS" gitleaks 'echo 8.30.1'
JQ="$TMP_ROOT/jq"
tools "$JQ" jq
NOCURL="$TMP_ROOT/nocurl"
stub "$NOCURL" curl 'exit 22'

# 1. with every tool present, everything is installed
bootstrap "$STUBS:$GITLEAKS:$JQ:$BASE"
check "bootstrap succeeds with every tool present" test "$BOOTSTRAP_EXIT" = 0
check "bootstrap installs everything"              grep -qx -- "--no-print-directory -C $REPO_ROOT sync-add" "$CALL"

# 2. a missing required tool aborts before anything is installed
bootstrap "$STUBS:$GITLEAKS:$BASE"
check "a missing jq aborts"                        test "$BOOTSTRAP_EXIT" != 0
check "a missing jq is named"                      grep -q "jq" "$TMP_ROOT/stderr"
check "a missing jq installs nothing"              test ! -s "$CALL"

# 3. without gitleaks, a failed download aborts before anything is installed
bootstrap "$STUBS:$NOCURL:$JQ:$BASE"
check "a failed gitleaks install aborts"           test "$BOOTSTRAP_EXIT" != 0
check "a failed gitleaks install installs nothing" test ! -s "$CALL"

# 4. --agent names the agents to serve
ALL="$STUBS:$GITLEAKS:$JQ:$BASE"
bootstrap "$ALL"
check "no --agent leaves the agents to detection"  test -z "$(cat "$CALL.agents")"
bootstrap "$ALL" --agent claude --agent codex
check "bootstrap succeeds with --agent"            test "$BOOTSTRAP_EXIT" = 0
check "--agent still installs everything"          grep -qx -- "--no-print-directory -C $REPO_ROOT sync-add" "$CALL"
check "--agent names the agents to serve"          test "$(cat "$CALL.agents")" = "claude codex"

# 5. an unknown agent aborts before anything is installed
bootstrap "$ALL" --agent gemini
check "an unknown agent aborts"                    test "$BOOTSTRAP_EXIT" != 0
check "an unknown agent is named"                  grep -q "gemini" "$TMP_ROOT/stderr"
check "an unknown agent installs nothing"          test ! -s "$CALL"

# 6. --agent without a name, or any other argument, aborts the same way
bootstrap "$ALL" --agent
check "--agent without a name aborts"              test "$BOOTSTRAP_EXIT" != 0 -a ! -s "$CALL"
bootstrap "$ALL" sync
check "any other argument aborts"                  test "$BOOTSTRAP_EXIT" != 0 -a ! -s "$CALL"
check "any other argument is named"                grep -q "sync" "$TMP_ROOT/stderr"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

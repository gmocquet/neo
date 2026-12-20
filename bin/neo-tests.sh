#!/usr/bin/env bash
# Test suite for the neo command and neo-link.sh. Run: bash neo-tests.sh
# Links into throwaway directories via NEO_BIN_DIR and replaces `make` with a
# stub that records how it is called and the agents it is given; never touches
# the real ~/bin and never installs anything.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
NEO="$SCRIPT_DIR/neo"
LINKER="$SCRIPT_DIR/neo-link.sh"
TMP_ROOT=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home"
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

linker() { # $1 = link|unlink, $2 = bin directory
  NEO_BIN_DIR="$2" bash "$LINKER" "$1"
}

# --- neo-link.sh -----------------------------------------------------------

BIN="$TMP_ROOT/bin"
mkdir -p "$BIN"
linker link "$BIN" >/dev/null
check "link installs the command"              test "$(readlink "$BIN/neo")" = "$NEO"
linker link "$BIN" >/dev/null
check "link is idempotent"                     test "$(ls "$BIN")" = neo

linker link "$TMP_ROOT/no-such-dir" >/dev/null
check "a missing directory is never created"   test ! -e "$TMP_ROOT/no-such-dir"

FOREIGN="$TMP_ROOT/foreign"
mkdir -p "$FOREIGN"
echo "someone else's neo" > "$FOREIGN/neo"
linker link "$FOREIGN" >/dev/null
check "a foreign command is never overwritten" test "$(cat "$FOREIGN/neo")" = "someone else's neo"
linker unlink "$FOREIGN" >/dev/null
check "unlink keeps a foreign command"         test -f "$FOREIGN/neo"

DANGLING="$TMP_ROOT/dangling"
mkdir -p "$DANGLING"
ln -s "$TMP_ROOT/gone" "$DANGLING/neo"
linker link "$DANGLING" >/dev/null
check "a dangling link is replaced"            test "$(readlink "$DANGLING/neo")" = "$NEO"

linker unlink "$BIN" >/dev/null
check "unlink removes the command"             test ! -e "$BIN/neo" -a ! -L "$BIN/neo"
linker unlink "$BIN" >/dev/null
check "unlink is idempotent"                   test -z "$(ls "$BIN")"

# --- neo -------------------------------------------------------------------

# Reached through a chain of symlinks, the second one relative, as from ~/bin.
linker link "$BIN" >/dev/null
mkdir -p "$TMP_ROOT/path"
ln -s ../bin/neo "$TMP_ROOT/path/neo"
check "neo finds the repository through symlinks" test "$("$TMP_ROOT/path/neo" home)" = "$REPO_ROOT"

STUBS="$TMP_ROOT/stubs"
mkdir -p "$STUBS"
printf '#!/usr/bin/env bash\necho "$*" > "$CALL"\necho "${NEO_AGENTS:-}" > "$CALL.agents"\n' > "$STUBS/make"
chmod +x "$STUBS/make"
export CALL="$TMP_ROOT/call"

runs() { # $1 = expected make arguments, $2... = neo arguments
  local expected=$1
  shift
  PATH="$STUBS:$PATH" "$BIN/neo" "$@" >/dev/null 2>&1
  [[ "$(cat "$CALL")" == "--no-print-directory -C $REPO_ROOT $expected" ]]
}

check "neo update runs the update target"      runs "update" update
check "neo update takes a version"             runs "update VERSION=v0.3.1" update v0.3.1
check "neo update latest reaches the update"   runs "update VERSION=latest" update latest
check "neo update keeps a make variable"       runs "update NEO_REMOTE_URL=/x" update NEO_REMOTE_URL=/x
check "neo sync is short for sync-add"         runs "sync-add" sync
check "neo unsync is short for sync-remove"    runs "sync-remove" unsync
check "neo versions runs the versions target"  runs "versions" versions
check "neo version runs the version target"    runs "version" version
check "neo alone lists the commands"           runs "help"
check "extra arguments reach make"             runs "versions CLAUDE_SKILLS_DIR=/x" versions CLAUDE_SKILLS_DIR=/x

# --- neo --agent -----------------------------------------------------------

serves() { # $1 = agents expected to reach make, $2 = expected make arguments, $3... = neo arguments
  local agents=$1
  shift
  runs "$@" && [[ "$(cat "$CALL.agents")" == "$agents" ]]
}

with() { # $1 = VARIABLE=value, $2... = command to run with it set
  local setting=$1
  shift
  (export "$setting"; "$@")
}

refuses() { # $@ = neo arguments that must fail without running make
  rm -f "$CALL"
  ! PATH="$STUBS:$PATH" "$BIN/neo" "$@" >/dev/null 2>"$TMP_ROOT/stderr" && [[ ! -e "$CALL" ]]
}

check "no --agent leaves the agents to detection" serves "" "update" update
check "neo update takes the agents to serve"   serves "claude cursor" "update" update --agent claude --agent cursor
check "neo update takes a version and agents"  serves "claude" "update VERSION=v0.3.1" update v0.3.1 --agent claude
check "the agents may come before the version" serves "claude" "update VERSION=v0.3.1" update --agent claude v0.3.1
check "neo sync takes the agents to serve"     serves "codex" "sync-add" sync --agent codex
check "--agent=<name> is understood"           serves "cursor" "sync-add" sync --agent=cursor
check "a list given by NEO_AGENTS is kept"     with NEO_AGENTS=cursor serves "cursor" "sync-add" sync
check "the agents may come before the command" serves "claude" "sync-add" --agent claude sync
check "an unknown agent runs nothing"          refuses update --agent gemini
check "an unknown agent is named"              grep -q "gemini" "$TMP_ROOT/stderr"
check "--agent without a name runs nothing"    refuses update --agent

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

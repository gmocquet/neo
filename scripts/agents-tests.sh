#!/usr/bin/env bash
# Test suite for agents.sh. Run: bash agents-tests.sh
# Works under throwaway HOME directories, with a PATH that holds no agent
# program beyond the stubs created here and CODEX_APP pointing at a throwaway
# application; never looks at the agents of the machine it runs on.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
LIB="$SCRIPT_DIR/agents.sh"
TMP_ROOT=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT
unset CODEX_HOME CURSOR_HOME NEO_AGENTS
export CODEX_APP="$TMP_ROOT/no-app"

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

refuses() { # $@ = command that must fail
  ! "$@"
}

with() { # $1 = VARIABLE=value, $2... = command to run with it set
  local setting=$1
  shift
  (export "$setting"; "$@")
}

# A PATH holding bash and nothing of an agent, and one holding stub programs.
TOOLS="$TMP_ROOT/tools"
STUBS="$TMP_ROOT/stubs"
mkdir -p "$TOOLS" "$STUBS"
ln -s "$(command -v bash)" "$TOOLS/bash"
for program in claude codex; do
  printf '#!/usr/bin/env bash\n' > "$STUBS/$program"
  chmod +x "$STUBS/$program"
done

new_home() { # $1 = case name; sets HOME to a fresh empty directory
  export HOME="$TMP_ROOT/$1/home"
  mkdir -p "$HOME"
}

sees() { # $1 = PATH, $2 = the agents expected present, separated by spaces
  local found
  found=$(PATH="$1" bash "$LIB" present) || return 1
  [[ "$(echo $found)" == "$2" ]]
}

program_of() { # $1 = PATH, $2 = agent; prints the program that drives it
  PATH="$1" bash "$LIB" command "$2"
}

flags() { # $@ = arguments; prints "<NEO_AGENTS>|<the other arguments>" as agents_take_flags leaves them
  PATH="$TOOLS" bash -uc 'source "$1"; shift; agents_take_flags "$@" || exit $?; echo "${NEO_AGENTS:-}|${AGENTS_REST[*]:-}"' _ "$LIB" "$@"
}

# 1. a machine that holds nothing of an agent has none
new_home empty
check "no directory and no program: no agent"       sees "$TOOLS" ""

# 2. a configuration directory makes its agent present
new_home directory
mkdir -p "$HOME/.codex"
check "a configuration directory: agent present"     sees "$TOOLS" codex
mkdir -p "$HOME/.claude" "$HOME/.cursor"
check "the three directories: three agents"          sees "$TOOLS" "claude codex cursor"

# 3. the directory variables of Codex and Cursor are honoured
new_home overrides
mkdir -p "$TMP_ROOT/elsewhere/codex" "$TMP_ROOT/elsewhere/cursor"
check "CODEX_HOME names the Codex directory"         with CODEX_HOME="$TMP_ROOT/elsewhere/codex" sees "$TOOLS" codex
check "CURSOR_HOME names the Cursor directory"       with CURSOR_HOME="$TMP_ROOT/elsewhere/cursor" sees "$TOOLS" cursor

# 4. a program on the PATH makes its agent present before it ever ran
new_home program
check "a program on the PATH: agent present"         sees "$STUBS:$TOOLS" "claude codex"
check "the program of Claude Code is the one found"  test "$(program_of "$STUBS:$TOOLS" claude)" = "$STUBS/claude"
check "no program: nothing to drive the agent"       refuses program_of "$TOOLS" claude
check "Cursor has no program"                        refuses program_of "$STUBS:$TOOLS" cursor

# 5. the codex embedded in the desktop application counts, after the PATH
new_home application
APP="$TMP_ROOT/app"
EMBEDDED="$APP/Contents/Resources/codex-cli/bin/codex"
mkdir -p "$(dirname "$EMBEDDED")"
printf '#!/usr/bin/env bash\n' > "$EMBEDDED"
chmod +x "$EMBEDDED"
check "codex in the application: Codex present"      with CODEX_APP="$APP" sees "$TOOLS" codex
check "codex in the application: that program"       test "$(CODEX_APP="$APP" program_of "$TOOLS" codex)" = "$EMBEDDED"
check "codex on the PATH wins over the application"  test "$(CODEX_APP="$APP" program_of "$STUBS:$TOOLS" codex)" = "$STUBS/codex"
check "an application without codex: Codex absent"   with CODEX_APP="$TMP_ROOT/tools" sees "$TOOLS" ""

# 6. a given list replaces the detection
new_home listed
mkdir -p "$HOME/.codex"
check "a list names agents the machine lacks"        with NEO_AGENTS="claude cursor" sees "$TOOLS" "claude cursor"
check "a list leaves out an agent that is there"     with NEO_AGENTS="claude" sees "$STUBS:$TOOLS" claude
check "an empty list is no list"                     with NEO_AGENTS="" sees "$TOOLS" codex

# 7. a name that is not an agent is refused, and named
check "an unknown name is refused"                   refuses env NEO_AGENTS="claude gemini" PATH="$TOOLS" bash "$LIB" present
NEO_AGENTS="claude gemini" PATH="$TOOLS" bash "$LIB" present >/dev/null 2>"$TMP_ROOT/stderr"
check "an unknown name is named"                     grep -q "gemini" "$TMP_ROOT/stderr"
check "the agents that exist are given"              grep -q "claude codex cursor" "$TMP_ROOT/stderr"

# 8. --agent options are taken out of the arguments and become the list
check "--agent options become the list"              test "$(flags --agent claude --agent cursor)" = "claude cursor|"
check "the other arguments are kept, in order"       test "$(flags v0.3.1 --agent codex X=1)" = "codex|v0.3.1 X=1"
check "--agent=<name> is understood"                 test "$(flags --agent=codex update)" = "codex|update"
check "no option leaves the arguments as they are"   test "$(flags update v0.3.1)" = "|update v0.3.1"
check "no argument at all is fine"                   test "$(flags)" = "|"
check "no option keeps a list already given"         test "$(NEO_AGENTS=cursor flags sync)" = "cursor|sync"
check "an option replaces a list already given"      test "$(NEO_AGENTS=cursor flags --agent claude)" = "claude|"
check "--agent without a name is refused"            refuses flags update --agent
check "--agent with an unknown name is refused"      refuses flags --agent gemini
check "the list reaches the commands run next"       test "$(PATH="$TOOLS" bash -uc 'source "$1"; agents_take_flags --agent claude; bash -c "echo \$NEO_AGENTS"' _ "$LIB")" = claude

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

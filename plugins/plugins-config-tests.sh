#!/usr/bin/env bash
# Test suite for plugins-config.sh. Run: bash plugins-config-tests.sh
# Works on a throwaway marketplace holding a dummy plugin, with stub `claude`
# and `codex` commands that only record how they are called, a throwaway Cursor
# directory and a throwaway HOME; never touches a real agent configuration, and
# never looks at the agents of the machine: the PATH holds the stubs or nothing,
# and CODEX_APP names a throwaway application.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
MANAGER="$SCRIPT_DIR/plugins-config.sh"
TMP_ROOT=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home"
unset CODEX_HOME NEO_AGENTS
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

# A marketplace with one plugin for the three agents and one for Claude Code only.
ROOT="$TMP_ROOT/repo"
mkdir -p "$ROOT/plugins/external/demo" "$ROOT/plugins/external/claude-only"
echo "v1" > "$ROOT/plugins/external/demo/README.md"
cat > "$ROOT/plugins/plugins.json" <<'EOF'
{
  "marketplace": {"name": "market", "owner": "someone"},
  "plugins": [
    {"name": "demo", "commit": "abc1234", "agents": ["claude", "codex", "cursor"]},
    {"name": "claude-only", "commit": "def5678", "agents": ["claude"]}
  ]
}
EOF

# Tools the manager needs, without any real agent CLI on the PATH.
TOOLS="$TMP_ROOT/tools"
mkdir -p "$TOOLS"
for tool in bash jq dirname basename mkdir rm cp cat; do
  ln -s "$(command -v "$tool")" "$TOOLS/$tool"
done

# Stub agent CLIs: record each call; STUB_FAIL makes them fail.
STUBS="$TMP_ROOT/stubs"
mkdir -p "$STUBS"
for cli in claude codex; do
  printf '#!/usr/bin/env bash\necho "%s $*" >> "$CALLS"\n[[ -z "${STUB_FAIL:-}" ]] || { echo "boom from %s"; exit 1; }\n' "$cli" "$cli" > "$STUBS/$cli"
  chmod +x "$STUBS/$cli"
done

manage() { # $1 = add|remove, $2 = PATH, $3 = Cursor directory
  CALLS="$CALLS" NEO_PLUGINS_ROOT="$ROOT" CURSOR_HOME="$3" PATH="$2" bash "$MANAGER" "$1"
}

called() { # $1 = exact recorded call
  grep -qxF "$1" "$CALLS"
}

CURSOR="$TMP_ROOT/cursor"
LOCAL="$CURSOR/plugins/local"
mkdir -p "$CURSOR"

# 1. add installs through each CLI and copies into Cursor
CALLS="$TMP_ROOT/calls-add"
: > "$CALLS"
manage add "$STUBS:$TOOLS" "$CURSOR" >/dev/null
check "claude: the repository is added as a marketplace" called "claude plugin marketplace add $ROOT"
check "claude: every plugin targeting it is installed"   called "claude plugin install demo@market"
check "claude: a plugin for it alone is installed"       called "claude plugin install claude-only@market"
check "codex: the repository is added as a marketplace"  called "codex plugin marketplace add $ROOT"
check "codex: its install subcommand is add"             called "codex plugin add demo@market"
check "codex: a plugin not targeting it is not installed" test "$(grep -c 'claude-only' "$CALLS")" = 1
check "cursor: the plugin is copied"                     test "$(cat "$LOCAL/demo/README.md")" = v1
check "cursor: the copy records the pinned commit"       test "$(cat "$LOCAL/demo/.neo-plugin")" = abc1234
check "cursor: a plugin not targeting it is not copied"  test ! -e "$LOCAL/claude-only"

# 2. add again refreshes its own Cursor copy
echo "v2" > "$ROOT/plugins/external/demo/README.md"
echo "stale" > "$LOCAL/demo/old-file.txt"
manage add "$STUBS:$TOOLS" "$CURSOR" >/dev/null
check "cursor: add again refreshes the copy"             test "$(cat "$LOCAL/demo/README.md")" = v2
check "cursor: add again drops files gone upstream"      test ! -e "$LOCAL/demo/old-file.txt"

# 3. a Cursor copy installed by something else is never overwritten
FOREIGN="$TMP_ROOT/cursor-foreign"
mkdir -p "$FOREIGN/plugins/local/demo"
echo "theirs" > "$FOREIGN/plugins/local/demo/README.md"
manage add "$STUBS:$TOOLS" "$FOREIGN" >/dev/null
check "cursor: a foreign copy is kept"                   test "$(cat "$FOREIGN/plugins/local/demo/README.md")" = theirs
manage remove "$STUBS:$TOOLS" "$FOREIGN" >/dev/null
check "cursor: remove keeps a foreign copy"              test -f "$FOREIGN/plugins/local/demo/README.md"

# 4. agents that are not installed are skipped
CALLS="$TMP_ROOT/calls-absent"
: > "$CALLS"
if manage add "$TOOLS" "$TMP_ROOT/no-cursor" >/dev/null 2>&1; then
  echo "PASS  absent agents are skipped without failing"
  PASS=$((PASS + 1))
else
  echo "FAIL  absent agents are skipped without failing"
  FAIL=$((FAIL + 1))
fi
check "absent agents: no CLI is called"                  test ! -s "$CALLS"
check "absent agents: no Cursor directory is created"    test ! -e "$TMP_ROOT/no-cursor"

# 5. a CLI that fails aborts the install and shows why
CALLS="$TMP_ROOT/calls-fail"
: > "$CALLS"
if STUB_FAIL=1 manage add "$STUBS:$TOOLS" "$CURSOR" >/dev/null 2>"$TMP_ROOT/stderr"; then
  echo "FAIL  a failing CLI aborts"
  FAIL=$((FAIL + 1))
else
  echo "PASS  a failing CLI aborts"
  PASS=$((PASS + 1))
fi
check "a failing CLI shows its output"                   grep -q "boom from claude" "$TMP_ROOT/stderr"

# 6. remove uninstalls through each CLI and deletes its own Cursor copy
CALLS="$TMP_ROOT/calls-remove"
: > "$CALLS"
manage remove "$STUBS:$TOOLS" "$CURSOR" >/dev/null
check "claude: remove uninstalls each plugin"            called "claude plugin uninstall demo@market"
check "claude: remove drops the marketplace"             called "claude plugin marketplace remove market"
check "codex: its uninstall subcommand is remove"        called "codex plugin remove demo@market"
check "codex: remove drops the marketplace"              called "codex plugin marketplace remove market"
check "cursor: remove deletes its own copy"              test ! -e "$LOCAL/demo"

# 7. remove with nothing installed is a harmless no-op
if STUB_FAIL=1 manage remove "$STUBS:$TOOLS" "$CURSOR" >/dev/null 2>&1; then
  echo "PASS  remove is idempotent"
  PASS=$((PASS + 1))
else
  echo "FAIL  remove is idempotent"
  FAIL=$((FAIL + 1))
fi

# 8. a plugin name that could leave the plugins directories is refused outright
BAD="$TMP_ROOT/bad"
mkdir -p "$BAD/plugins/external" "$BAD/cursor/plugins/keep"
echo "untouched" > "$BAD/cursor/plugins/keep/file.txt"
cat > "$BAD/plugins/plugins.json" <<'EOF'
{
  "marketplace": {"name": "market", "owner": "someone"},
  "plugins": [{"name": "../keep", "commit": "abc1234", "agents": ["claude", "codex", "cursor"]}]
}
EOF
CALLS="$TMP_ROOT/calls-bad"
: > "$CALLS"
for action in add remove; do
  if CALLS="$CALLS" NEO_PLUGINS_ROOT="$BAD" CURSOR_HOME="$BAD/cursor" PATH="$STUBS:$TOOLS" bash "$MANAGER" "$action" >/dev/null 2>&1; then
    echo "FAIL  $action refuses an unsafe plugin name"
    FAIL=$((FAIL + 1))
  else
    echo "PASS  $action refuses an unsafe plugin name"
    PASS=$((PASS + 1))
  fi
done
check "an unsafe plugin name reaches no agent"            test ! -s "$CALLS"
check "an unsafe plugin name touches no directory"        test "$(cat "$BAD/cursor/plugins/keep/file.txt")" = untouched

# 9. the codex embedded in the desktop application installs the Codex plugins
APP="$TMP_ROOT/app"
mkdir -p "$APP/Contents/Resources/codex-cli/bin"
cp "$STUBS/codex" "$APP/Contents/Resources/codex-cli/bin/codex"
CALLS="$TMP_ROOT/calls-app"
: > "$CALLS"
CODEX_APP="$APP" manage add "$TOOLS" "$TMP_ROOT/no-cursor" >/dev/null
check "codex in the application: marketplace added"      called "codex plugin marketplace add $ROOT"
check "codex in the application: plugin installed"       called "codex plugin add demo@market"
check "codex in the application: no other agent served"  test "$(grep -c '^claude' "$CALLS")" = 0
: > "$CALLS"
CODEX_APP="$APP" manage remove "$TOOLS" "$TMP_ROOT/no-cursor" >/dev/null
check "codex in the application: plugin removed"         called "codex plugin remove demo@market"

# 10. an agent that is there without a program is reported, and nothing fails
DIRS="$TMP_ROOT/home-dirs"
mkdir -p "$DIRS/.claude" "$DIRS/.codex"
CALLS="$TMP_ROOT/calls-dirs"
: > "$CALLS"
if HOME="$DIRS" manage add "$TOOLS" "$TMP_ROOT/no-cursor" >"$TMP_ROOT/dirs.out" 2>&1; then
  echo "PASS  an agent without a program does not fail the install"
  PASS=$((PASS + 1))
else
  echo "FAIL  an agent without a program does not fail the install"
  FAIL=$((FAIL + 1))
fi
check "claude without a program: plugins reported"       grep -q "^SKIP    claude plugins — no 'claude' program" "$TMP_ROOT/dirs.out"
check "codex without a program: plugins reported"        grep -q "^SKIP    codex plugins — no 'codex' program" "$TMP_ROOT/dirs.out"
check "an absent agent is reported as not installed"     grep -q "^SKIP    cursor plugins — cursor is not installed" "$TMP_ROOT/dirs.out"
check "an agent without a program: no CLI is called"     test ! -s "$CALLS"

# 11. a given list replaces the detection: the agents left out are not served,
#     and what the one named needs is created
CALLS="$TMP_ROOT/calls-listed"
: > "$CALLS"
LISTED="$TMP_ROOT/cursor-listed"
NEO_AGENTS="cursor" manage add "$STUBS:$TOOLS" "$LISTED" >/dev/null
check "a list: the agent named is served"                test "$(cat "$LISTED/plugins/local/demo/.neo-plugin")" = abc1234
check "a list: the agents left out are not served"       test ! -s "$CALLS"

# 12. remove reaches the agents a list leaves out
NEO_AGENTS="claude" manage remove "$STUBS:$TOOLS" "$LISTED" >/dev/null
check "remove reaches an agent left out: Codex"          called "codex plugin remove demo@market"
check "remove reaches an agent left out: Cursor"         test ! -e "$LISTED/plugins/local/demo"

# 13. a name that is not an agent aborts before anything is installed
CALLS="$TMP_ROOT/calls-unknown"
: > "$CALLS"
if NEO_AGENTS="claude gemini" manage add "$STUBS:$TOOLS" "$TMP_ROOT/cursor-unknown" >/dev/null 2>&1; then
  echo "FAIL  unknown agent name aborts"
  FAIL=$((FAIL + 1))
else
  echo "PASS  unknown agent name aborts"
  PASS=$((PASS + 1))
fi
check "unknown agent name: no CLI is called"             test ! -s "$CALLS"
check "unknown agent name: nothing is created"           test ! -e "$TMP_ROOT/cursor-unknown"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

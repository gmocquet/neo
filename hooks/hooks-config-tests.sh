#!/usr/bin/env bash
# Test suite for hooks-config.sh. Run: bash hooks-config-tests.sh
# Operates on throwaway files via CLAUDE_SETTINGS_FILE, CODEX_HOOKS_FILE and
# CURSOR_HOOKS_FILE, under a throwaway HOME and with the agents named through
# NEO_AGENTS; never touches the real ~/.claude/settings.json,
# ~/.codex/hooks.json or ~/.cursor/hooks.json, and never looks at the agents of
# the machine.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
MANAGER="$SCRIPT_DIR/hooks-config.sh"
TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home"
unset CODEX_HOME CURSOR_HOME
export CODEX_APP="$TMP_ROOT/no-app"
SERVED="claude codex cursor"

GUARD_CMD="$SCRIPT_DIR/no-secrets-on-commit/gitleaks-guard.sh"
ATTR_CMD="$SCRIPT_DIR/no-ai-attribution-on-commit/attribution-guard.sh"
PASS=0
FAIL=0

check() { # $1 = test name, $2 = jq assertion, $3 = settings file
  if jq -e "$2" "$3" >/dev/null 2>&1; then
    echo "PASS  $1"
    PASS=$((PASS + 1))
  else
    echo "FAIL  $1 — assertion: $2"
    sed 's/^/      /' "$3"
    FAIL=$((FAIL + 1))
  fi
}

manage() { # $1 = add|remove, $2 = case directory holding the three files; SERVED names the agents present
  NEO_AGENTS="$SERVED" CLAUDE_SETTINGS_FILE="$2/claude.json" CODEX_HOOKS_FILE="$2/codex.json" CURSOR_HOOKS_FILE="$2/cursor.json" \
    bash "$MANAGER" "$1"
}

ours() { # $1 = hooks file; prints how many entries of this repository it holds
  jq --arg dir "$SCRIPT_DIR/" '[.. | strings | select(startswith($dir))] | length' "$1"
}

# --- Claude Code ------------------------------------------------------------

# 1. add on a missing file creates it with only our hooks (one Bash matcher group)
C1="$TMP_ROOT/missing"
manage add "$C1" >/dev/null
check "add creates the settings file"      '(keys == ["hooks"]) and (.hooks | keys == ["PreToolUse"]) and (.hooks.PreToolUse | length == 1)' "$C1/claude.json"
check "add registers every repo hook"      "[.hooks.PreToolUse[].hooks[].command] | sort == ([\"$ATTR_CMD\", \"$GUARD_CMD\"] | sort)" "$C1/claude.json"

# 2. add is idempotent
manage add "$C1" >/dev/null
check "add twice registers a single entry" "[.hooks.PreToolUse[].hooks[] | select(.command == \"$GUARD_CMD\")] | length == 1" "$C1/claude.json"

# 3. add preserves an existing config, including foreign hooks on the same matcher
C2="$TMP_ROOT/existing"
mkdir -p "$C2"
cat > "$C2/claude.json" <<'EOF'
{
  "model": "opus",
  "permissions": {"allow": ["Bash(ls:*)"]},
  "hooks": {"PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "/elsewhere/other.sh"}]}]}
}
EOF
cat > "$C2/codex.json" <<'EOF'
{
  "description": "my hooks",
  "hooks": {"PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "/elsewhere/codex.sh", "statusMessage": "Checking"}]}]}
}
EOF
cat > "$C2/cursor.json" <<'EOF'
{
  "version": 1,
  "hooks": {
    "preToolUse": [{"command": "'/elsewhere/secrets.sh'", "timeout": 60, "failClosed": false, "matcher": "Read"}],
    "beforeSubmitPrompt": [{"command": "'/elsewhere/prompt.sh'", "matcher": "UserPromptSubmit"}]
  }
}
EOF
manage add "$C2" >/dev/null
check "add keeps unrelated settings keys"  '.model == "opus" and .permissions.allow == ["Bash(ls:*)"]' "$C2/claude.json"
check "add keeps foreign hooks"            '[.hooks.PreToolUse[].hooks[].command] | index("/elsewhere/other.sh") != null' "$C2/claude.json"
check "add appends ours next to them"      "[.hooks.PreToolUse[].hooks[].command] | index(\"$GUARD_CMD\") != null" "$C2/claude.json"

# --- Codex ------------------------------------------------------------------

check "codex: add creates the hooks file"  "[.hooks.PreToolUse[] | select(.matcher == \"Bash\") | .hooks[].command] | sort == ([\"$ATTR_CMD\", \"$GUARD_CMD\"] | sort)" "$C1/codex.json"
check "codex: hooks keep the command type" '[.hooks.PreToolUse[].hooks[].type] | unique == ["command"]' "$C1/codex.json"
check "codex: add twice registers once"    "[.hooks.PreToolUse[].hooks[] | select(.command == \"$GUARD_CMD\")] | length == 1" "$C1/codex.json"
check "codex: add keeps foreign hooks"     '.description == "my hooks" and ([.hooks.PreToolUse[].hooks[] | select(.command == "/elsewhere/codex.sh") | .statusMessage] == ["Checking"])' "$C2/codex.json"

# --- Cursor -----------------------------------------------------------------

check "cursor: add creates a version 1 file" '.version == 1 and (.hooks | keys == ["preToolUse"])' "$C1/cursor.json"
check "cursor: entries are flat and target Shell" "[.hooks.preToolUse[] | select(.matcher == \"Shell\") | .command] | sort == ([\"$ATTR_CMD\", \"$GUARD_CMD\"] | sort)" "$C1/cursor.json"
check "cursor: entries carry the timeout"  "[.hooks.preToolUse[] | select(.command == \"$GUARD_CMD\") | .timeout] == [30]" "$C1/cursor.json"
check "cursor: add twice registers once"   "[.hooks.preToolUse[] | select(.command == \"$GUARD_CMD\")] | length == 1" "$C1/cursor.json"
check "cursor: add keeps foreign hooks"    '(.hooks.preToolUse[0] == {"command": "'"'"'/elsewhere/secrets.sh'"'"'", "timeout": 60, "failClosed": false, "matcher": "Read"}) and (.hooks.beforeSubmitPrompt | length == 1)' "$C2/cursor.json"

# --- remove -----------------------------------------------------------------

# 4. remove deletes only our hooks, in the three files
manage remove "$C2" >/dev/null
check "remove keeps foreign hooks"         '[.hooks.PreToolUse[].hooks[].command] == ["/elsewhere/other.sh"]' "$C2/claude.json"
check "remove keeps unrelated settings"    '.model == "opus"' "$C2/claude.json"
check "codex: remove keeps foreign hooks"  '[.hooks.PreToolUse[].hooks[].command] == ["/elsewhere/codex.sh"]' "$C2/codex.json"
check "cursor: remove keeps foreign hooks" '([.hooks.preToolUse[].command] == ["'"'"'/elsewhere/secrets.sh'"'"'"]) and (.hooks.beforeSubmitPrompt | length == 1) and .version == 1' "$C2/cursor.json"

# 5. remove without our hooks present is a harmless no-op
manage remove "$C2" >/dev/null
check "remove is idempotent"               '[.hooks.PreToolUse[].hooks[].command] == ["/elsewhere/other.sh"]' "$C2/claude.json"

# 6. add then remove on fresh files leaves empty structures
C3="$TMP_ROOT/roundtrip"
manage add "$C3" >/dev/null
manage remove "$C3" >/dev/null
check "remove cleans empty hook structures" '. == {}' "$C3/claude.json"
check "codex: remove cleans empty hook structures" '. == {}' "$C3/codex.json"
check "cursor: remove leaves a valid empty file" '. == {"version": 1, "hooks": {}}' "$C3/cursor.json"

# 7. remove never creates a file
C4="$TMP_ROOT/absent"
manage remove "$C4" >/dev/null
if [[ ! -e "$C4/claude.json" && ! -e "$C4/codex.json" && ! -e "$C4/cursor.json" ]]; then
  echo "PASS  remove creates no file"
  PASS=$((PASS + 1))
else
  echo "FAIL  remove created a file"
  FAIL=$((FAIL + 1))
fi

# 8. an invalid settings file is never overwritten
C5="$TMP_ROOT/broken"
mkdir -p "$C5"
echo '{not json' > "$C5/claude.json"
if manage add "$C5" >/dev/null 2>&1; then
  echo "FAIL  invalid settings file aborts"
  FAIL=$((FAIL + 1))
else
  if [[ "$(cat "$C5/claude.json")" == '{not json' ]]; then
    echo "PASS  invalid settings file aborts untouched"
    PASS=$((PASS + 1))
  else
    echo "FAIL  invalid settings file was modified"
    FAIL=$((FAIL + 1))
  fi
fi

# 9. the default targets resolve under HOME (here a throwaway one), and are
#    created for the agents that are named
NEO_AGENTS="claude codex cursor" bash "$MANAGER" add >/dev/null
check "defaults: Claude Code settings under HOME" '.hooks.PreToolUse | length == 1' "$HOME/.claude/settings.json"
check "defaults: Codex hooks under HOME"   '.hooks.PreToolUse | length == 1' "$HOME/.codex/hooks.json"
check "defaults: Cursor hooks under HOME"  '.hooks.preToolUse | length == 2' "$HOME/.cursor/hooks.json"

# --- agents that are not installed ----------------------------------------

verify() { # $1 = test name, $2... = command that must succeed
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

# 10. an absent agent is skipped, reported, and nothing is created for it
C6="$TMP_ROOT/claude-only"
SERVED="claude"
manage add "$C6" >"$TMP_ROOT/claude-only.out"
check "absent agents: the agent present is served" '.hooks.PreToolUse | length == 1' "$C6/claude.json"
verify "absent agents: no Codex file is created"   test ! -e "$C6/codex.json"
verify "absent agents: no Cursor file is created"  test ! -e "$C6/cursor.json"
verify "absent agents: Codex is reported"          grep -q "^SKIP    codex hooks — codex is not installed" "$TMP_ROOT/claude-only.out"
verify "absent agents: Cursor is reported"         grep -q "^SKIP    cursor hooks — cursor is not installed" "$TMP_ROOT/claude-only.out"

# 11. under the default targets, the directory of an absent agent is not created
HOME="$TMP_ROOT/home-claude" NEO_AGENTS="claude" bash "$MANAGER" add >/dev/null
verify "absent agents: Claude Code is served under HOME" test -f "$TMP_ROOT/home-claude/.claude/settings.json"
verify "absent agents: no ~/.codex is created"     test ! -e "$TMP_ROOT/home-claude/.codex"
verify "absent agents: no ~/.cursor is created"    test ! -e "$TMP_ROOT/home-claude/.cursor"

# 12. add removes nothing for an agent that is gone, remove still reaches it
C7="$TMP_ROOT/gone"
SERVED="claude codex cursor"
manage add "$C7" >/dev/null
SERVED="claude"
manage add "$C7" >/dev/null
verify "an agent gone keeps its hooks on add"      test "$(ours "$C7/cursor.json")" = 2
manage remove "$C7" >/dev/null
verify "remove still reaches an agent gone"        test "$(ours "$C7/cursor.json")" = 0
verify "codex: remove still reaches an agent gone" test "$(ours "$C7/codex.json")" = 0

# 13. a name that is not an agent aborts before any write
C8="$TMP_ROOT/unknown"
SERVED="claude gemini"
if manage add "$C8" >/dev/null 2>&1; then
  echo "FAIL  unknown agent name aborts"
  FAIL=$((FAIL + 1))
else
  echo "PASS  unknown agent name aborts"
  PASS=$((PASS + 1))
fi
verify "unknown agent name writes nothing"         test ! -e "$C8"

# 14. without a list, an agent is served because its directory exists: only the
#     tools the manager needs are on the PATH, so no agent program is found
TOOLS="$TMP_ROOT/tools"
mkdir -p "$TOOLS" "$TMP_ROOT/home-cursor/.cursor"
for tool in bash jq dirname basename mkdir mv awk sed cat; do
  ln -s "$(command -v "$tool")" "$TOOLS/$tool"
done
HOME="$TMP_ROOT/home-cursor" PATH="$TOOLS" bash "$MANAGER" add >/dev/null
verify "detection: the agent with a directory is served" test "$(ours "$TMP_ROOT/home-cursor/.cursor/hooks.json")" = 2
verify "detection: no ~/.claude is created"        test ! -e "$TMP_ROOT/home-cursor/.claude"
verify "detection: no ~/.codex is created"         test ! -e "$TMP_ROOT/home-cursor/.codex"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

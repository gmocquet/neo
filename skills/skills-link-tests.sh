#!/usr/bin/env bash
# Test suite for skills-link.sh. Run: bash skills-link-tests.sh
# Works on a throwaway source tree and throwaway target directories via
# NEO_SKILLS_ROOT, CLAUDE_SKILLS_DIR and AGENTS_SKILLS_DIR, under a throwaway
# HOME and with the agents named through NEO_AGENTS; never touches the real
# ~/.claude/skills or ~/.agents/skills, and never looks at the agents of the
# machine.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
LINKER="$SCRIPT_DIR/skills-link.sh"
TMP_ROOT=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT
export HOME="$TMP_ROOT/home"
unset CODEX_HOME CURSOR_HOME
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

make_skill() { # $1 = skill directory
  mkdir -p "$1"
  printf -- '---\nname: %s\n---\n' "$(basename "$1")" > "$1/SKILL.md"
}

new_case() { # $1 = case name; sets ROOT, CLAUDE and AGENTS to fresh directories, and the three agents present
  SERVED="claude codex cursor"
  ROOT="$TMP_ROOT/$1/skills"
  CLAUDE="$TMP_ROOT/$1/claude"
  AGENTS="$TMP_ROOT/$1/agents"
  make_skill "$ROOT/own/alpha"
  make_skill "$ROOT/own/beta"
  mkdir -p "$ROOT/own/not-a-skill"
  make_skill "$ROOT/external/.agents/skills/gamma"
}

run() { # $1 = link|unlink
  NEO_AGENTS="$SERVED" NEO_SKILLS_ROOT="$ROOT" CLAUDE_SKILLS_DIR="$CLAUDE" AGENTS_SKILLS_DIR="$AGENTS" bash "$LINKER" "$1"
}

points_to() { # $1 = symlink, $2 = expected target
  [[ -L "$1" && "$(readlink "$1")" == "$2" ]]
}

entries() { # $1 = directory; prints its entry names on one line
  ls -A "$1" | tr '\n' ' '
}

# 1. link installs the union of own and external into both agent directories
new_case install
run link >/dev/null
check "link installs an own skill for Claude Code"    points_to "$CLAUDE/alpha" "$ROOT/own/alpha"
check "link installs an external skill for Claude Code" points_to "$CLAUDE/gamma" "$ROOT/external/.agents/skills/gamma"
check "link installs the same set for Codex and Cursor" test "$(entries "$AGENTS")" = "alpha beta gamma "
check "link ignores a directory without SKILL.md"     test ! -e "$CLAUDE/not-a-skill"

# 2. link is idempotent
run link >/dev/null
check "link twice keeps a single entry per skill"     test "$(entries "$CLAUDE")" = "alpha beta gamma "
check "link twice keeps the links valid"              points_to "$CLAUDE/beta" "$ROOT/own/beta"

# 3. a real directory or a live foreign symlink is never overwritten
new_case foreign
mkdir -p "$CLAUDE/alpha" "$TMP_ROOT/foreign/elsewhere"
echo "mine" > "$CLAUDE/alpha/keep.txt"
ln -s "$TMP_ROOT/foreign/elsewhere" "$CLAUDE/beta"
run link >/dev/null
check "link keeps a real directory"                   test -f "$CLAUDE/alpha/keep.txt" -a ! -L "$CLAUDE/alpha"
check "link keeps a live foreign symlink"             points_to "$CLAUDE/beta" "$TMP_ROOT/foreign/elsewhere"
check "link still installs the other skills"          points_to "$CLAUDE/gamma" "$ROOT/external/.agents/skills/gamma"

# 4. a dangling symlink is replaced
new_case dangling
mkdir -p "$CLAUDE"
ln -s "$TMP_ROOT/dangling/gone" "$CLAUDE/alpha"
run link >/dev/null
check "link replaces a dangling symlink"              points_to "$CLAUDE/alpha" "$ROOT/own/alpha"

# 5. the same name in own and external aborts before any write
new_case conflict
make_skill "$ROOT/external/.agents/skills/alpha"
if run link >/dev/null 2>&1; then
  echo "FAIL  duplicate skill name aborts"
  FAIL=$((FAIL + 1))
else
  echo "PASS  duplicate skill name aborts"
  PASS=$((PASS + 1))
fi
check "duplicate skill name writes nothing"           test ! -e "$CLAUDE" -a ! -e "$AGENTS"

# 6. a skill removed from the repository loses its link on the next link
new_case removed
run link >/dev/null
rm -rf "$ROOT/own/beta"
run link >/dev/null
check "link prunes a removed skill for Claude Code"   test "$(entries "$CLAUDE")" = "alpha gamma "
check "link prunes a removed skill for Codex and Cursor" test "$(entries "$AGENTS")" = "alpha gamma "

# 7. a skill moved inside the source tree is re-pointed, not duplicated
new_case moved
mkdir -p "$CLAUDE"
ln -s "$ROOT/alpha" "$CLAUDE/alpha"
run link >/dev/null
check "link re-points a link left by an older layout" points_to "$CLAUDE/alpha" "$ROOT/own/alpha"

# 8. unlink removes only what link installed
new_case unlink
mkdir -p "$CLAUDE/real" "$TMP_ROOT/unlink/elsewhere"
ln -s "$TMP_ROOT/unlink/elsewhere" "$CLAUDE/foreign"
run link >/dev/null
run unlink >/dev/null
check "unlink removes our links and keeps the rest"   test "$(entries "$CLAUDE")" = "foreign real "
check "unlink empties the Codex and Cursor directory" test -z "$(entries "$AGENTS")"
run unlink >/dev/null
check "unlink is idempotent"                          test "$(entries "$CLAUDE")" = "foreign real "

# 9. a directory none of whose agents is present is skipped, and not created
new_case claude-only
SERVED="claude"
run link >"$TMP_ROOT/claude-only/output"
check "Claude Code alone: its directory is served"    test "$(entries "$CLAUDE")" = "alpha beta gamma "
check "Claude Code alone: the shared one is not created" test ! -e "$AGENTS"
check "Claude Code alone: the shared one is reported" grep -q "^SKIP    $AGENTS " "$TMP_ROOT/claude-only/output"

# 10. the shared directory is served as soon as one of its agents is present
new_case cursor-only
SERVED="cursor"
run link >"$TMP_ROOT/cursor-only/output"
check "Cursor alone: the shared directory is served"  test "$(entries "$AGENTS")" = "alpha beta gamma "
check "Cursor alone: Claude Code's is not created"    test ! -e "$CLAUDE"
check "Cursor alone: Claude Code's is reported"       grep -q "^SKIP    $CLAUDE " "$TMP_ROOT/cursor-only/output"
new_case codex-only
SERVED="codex"
run link >/dev/null
check "Codex alone: the shared directory is served"   test "$(entries "$AGENTS")" = "alpha beta gamma "

# 11. unlink reaches a directory whose agents are gone, link leaves it alone
new_case gone
run link >/dev/null
SERVED="claude"
rm -rf "$ROOT/own/beta"
run link >/dev/null
check "link prunes nothing for agents that are gone"  test "$(entries "$AGENTS")" = "alpha beta gamma "
run unlink >/dev/null
check "unlink still empties their directory"          test -z "$(entries "$AGENTS")"

# 12. a name that is not an agent aborts before any write
new_case unknown
SERVED="claude gemini"
if run link >/dev/null 2>&1; then
  echo "FAIL  unknown agent name aborts"
  FAIL=$((FAIL + 1))
else
  echo "PASS  unknown agent name aborts"
  PASS=$((PASS + 1))
fi
check "unknown agent name writes nothing"             test ! -e "$CLAUDE" -a ! -e "$AGENTS"

# 13. the repository's own skills are installable by every agent: Cursor requires
#     the SKILL.md name to equal the directory name, and names must be unique.
REPO_SKILLS=$(for dir in "$SCRIPT_DIR"/own/*/ "$SCRIPT_DIR"/external/.agents/skills/*/; do
  [[ -f "$dir/SKILL.md" ]] && printf '%s %s\n' "$(basename "$dir")" "$(sed -n 's/^name: *//p' "$dir/SKILL.md" | head -1)"
done)
check "repository holds at least one skill"           test -n "$REPO_SKILLS"
check "every SKILL.md name equals its directory name" test -z "$(awk '$1 != $2' <<<"$REPO_SKILLS")"
check "repository skill names are unique"             test -z "$(cut -d' ' -f1 <<<"$REPO_SKILLS" | sort | uniq -d)"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

#!/usr/bin/env bash
# Link/unlink this repository's skills into the user-level skill directories of
# the coding agents.
#
# Usage: skills-link.sh link|unlink
#
# Sources are the union of skills/own/<name>/ (written here) and
# skills/external/.agents/skills/<name>/ (vendored from elsewhere); a directory
# counts as a skill when it holds a SKILL.md.
#
# Targets default to ~/.claude/skills (Claude Code) and ~/.agents/skills (Codex,
# Cursor) and can be overridden with CLAUDE_SKILLS_DIR and AGENTS_SKILLS_DIR;
# NEO_SKILLS_ROOT overrides the source tree (both are used by the tests).
#
# link only serves a target when an agent that reads it is present, as
# scripts/agents.sh decides it; another target is neither created nor pruned.
# unlink covers both targets whatever the agents present.
#
# Only symlinks pointing into the source tree are ever refreshed or removed. A
# real file or directory, or a live symlink installed by something else, is
# left untouched and reported.

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$SCRIPT_DIR/../scripts/agents.sh"
SKILLS_ROOT=${NEO_SKILLS_ROOT:-$SCRIPT_DIR}
OWN_DIR="$SKILLS_ROOT/own"
EXTERNAL_DIR="$SKILLS_ROOT/external/.agents/skills"
CLAUDE_TARGET=${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}
AGENTS_TARGET=${AGENTS_SKILLS_DIR:-$HOME/.agents/skills}

collect_skills() { # prints one "name<TAB>path" line per skill
  local root dir
  for root in "$OWN_DIR" "$EXTERNAL_DIR"; do
    for dir in "$root"/*/; do
      dir=${dir%/}
      [[ -f "$dir/SKILL.md" ]] || continue
      printf '%s\t%s\n' "$(basename "$dir")" "$dir"
    done
  done
}

is_ours() { # $1 = symlink path
  [[ "$(readlink "$1")" == "$SKILLS_ROOT"/* ]]
}

prune_stale() { # $1 = target dir, $2 = skill names, one per line
  local entry
  for entry in "$1"/*; do
    [[ -L "$entry" ]] && is_ours "$entry" || continue
    if ! grep -qxF "$(basename "$entry")" <<<"$2"; then
      rm "$entry"
      echo "PRUNE   $entry"
    fi
  done
}

link_skills() {
  local skills names duplicates target name src dst
  local targets=()
  agents_check
  skills=$(collect_skills)
  names=$(cut -f1 <<<"$skills")
  duplicates=$(sort <<<"$names" | uniq -d | tr '\n' ' ')
  if [[ -n "${duplicates// /}" ]]; then
    echo "ERROR  skill name(s) present in both own and external: $duplicates— nothing installed." >&2
    return 1
  fi
  if agent_present claude; then
    targets+=("$CLAUDE_TARGET")
  else
    echo "SKIP    $CLAUDE_TARGET — Claude Code is not installed"
  fi
  if agent_present codex || agent_present cursor; then
    targets+=("$AGENTS_TARGET")
  else
    echo "SKIP    $AGENTS_TARGET — neither Codex nor Cursor is installed"
  fi
  for target in ${targets[@]+"${targets[@]}"}; do
    mkdir -p "$target"
    prune_stale "$target" "$names"
    while IFS=$'\t' read -r name src; do
      [[ -n "$name" ]] || continue
      dst="$target/$name"
      if [[ -L "$dst" ]] && ! is_ours "$dst" && [[ -e "$dst" ]]; then
        echo "SKIP    $dst is a symlink that was not installed from this repository"
      elif [[ -e "$dst" && ! -L "$dst" ]]; then
        echo "SKIP    $dst already exists and is not a symlink (resolve manually)"
      else
        ln -sfn "$src" "$dst"
        echo "LINK    $dst -> $src"
      fi
    done <<<"$skills"
  done
}

unlink_skills() {
  local target entry
  for target in "$CLAUDE_TARGET" "$AGENTS_TARGET"; do
    for entry in "$target"/*; do
      [[ -L "$entry" ]] && is_ours "$entry" || continue
      rm "$entry"
      echo "UNLINK  $entry"
    done
  done
}

main() {
  case "${1:-}" in
    link) link_skills ;;
    unlink) unlink_skills ;;
    *)
      echo "Usage: $(basename "$0") link|unlink" >&2
      return 1
      ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

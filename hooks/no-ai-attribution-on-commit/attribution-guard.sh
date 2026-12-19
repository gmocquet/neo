#!/usr/bin/env bash
# Pre-tool-use hook for Claude Code, Codex and Cursor: block `git commit` and
# `gh pr create/edit` commands whose message or description carries an AI
# attribution (Co-Authored-By: Claude, "Generated with Claude Code", "Powered
# by Claude", ...).
#
# The input/output contract of each agent is handled by ../hook-lib.sh: the
# tool call arrives as JSON on stdin, exit 0 allows it and exit 2 blocks it
# with the reason fed back to the agent.
#
# The check runs on the command string itself, which is where agents put the
# message (`git commit -m ...`, `gh pr create --body ...`). A message edited
# interactively or read from a file (-F) is not visible here — acceptable, as
# the threat model is the agent authoring the attribution inline.

set -u

# shellcheck source=../hook-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/../hook-lib.sh"

# Attribution-specific phrasings only — a plain mention of Claude/Claude Code
# in a commit message must NOT trigger.
ATTRIBUTION_PATTERNS=(
  'co-authored-by:[^"]*(claude|anthropic)'
  '(generated|written|created|authored) (with|by)[^"]*(claude|anthropic)'
  'powered by[^"]*claude'
  'claude-session:'
)

is_commit_or_pr() {
  local command=$1
  [[ "$command" =~ git([[:space:]]+[^[:space:]]+)*[[:space:]]+commit ]] ||
    [[ "$command" =~ gh[[:space:]]+pr[[:space:]]+(create|edit) ]]
}

find_attribution() { # prints the first matching pattern, returns 1 if none match
  local command=$1 pattern
  for pattern in "${ATTRIBUTION_PATTERNS[@]}"; do
    if grep -qiE "$pattern" <<<"$command"; then
      echo "$pattern"
      return 0
    fi
  done
  return 1
}

main() {
  local matched
  hook_read
  [[ -n "$HOOK_AGENT" ]] || return 0
  if is_commit_or_pr "$HOOK_COMMAND" && matched=$(find_attribution "$HOOK_COMMAND"); then
    hook_deny "no-ai-attribution-on-commit: AI attribution detected — command blocked.
Matched pattern: $matched
This repository's convention (see AGENTS.md) forbids AI attribution in commits and PRs:
no 'Co-Authored-By: Claude', no 'Generated with Claude Code', no 'Powered by Claude'.
Rewrite the message without the attribution, then retry."
  else
    hook_allow
  fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
  exit $?
fi

#!/usr/bin/env bash
# Pre-tool-use hook for Claude Code, Codex and Cursor: block `git commit` when
# gitleaks finds secrets in the staged changes.
#
# The input/output contract of each agent is handled by ../hook-lib.sh: the
# tool call arrives as JSON on stdin, exit 0 allows it and exit 2 blocks it
# with the reason fed back to the agent.
#
# Known limitation: the scan runs in the session cwd reported by the harness,
# so a compound command such as `cd /elsewhere && git commit` is scanned in the
# wrong directory. Commits issued from the session working directory — the
# normal agent behavior — are always covered.

set -u

# shellcheck source=../hook-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/../hook-lib.sh"

is_git_commit() {
  local command=$1
  [[ "$command" =~ git([[:space:]]+[^[:space:]]+)*[[:space:]]+commit ]]
}

scan_staged() { # $1 = directory; prints the reason and fails when the commit must be blocked
  local workdir=$1 report
  if ! command -v gitleaks >/dev/null 2>&1; then
    echo "no-secrets-on-commit: gitleaks is not installed — blocking commit (fail-closed). Install it with: brew install gitleaks"
    return 1
  fi
  if ! report=$(cd "$workdir" && gitleaks git --pre-commit --staged --redact --no-banner --no-color -v 2>&1); then
    echo "no-secrets-on-commit: gitleaks flagged the staged changes — commit blocked."
    echo "$report"
    echo "Remove the secret, or allowlist a known-fake credential via the repo's .gitleaks.toml / a 'gitleaks:allow' comment, then retry."
    return 1
  fi
}

main() {
  local cwd reason
  hook_read
  [[ -n "$HOOK_AGENT" ]] || return 0
  if ! is_git_commit "$HOOK_COMMAND"; then
    hook_allow
    return
  fi
  cwd=$HOOK_CWD
  [[ -n "$cwd" && -d "$cwd" ]] || cwd=$PWD
  if reason=$(scan_staged "$cwd"); then
    hook_allow
  else
    hook_deny "$reason"
  fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
  exit $?
fi

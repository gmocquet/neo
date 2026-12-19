#!/usr/bin/env bash
# Input/output contract shared by the hooks, across the three coding agents.
#
# Every agent sends the tool call as JSON on stdin, with tool_name,
# tool_input.command and cwd. They differ on two points:
#   - Claude Code and Codex name the shell tool "Bash" and read the verdict
#     from the exit code: 0 allows, 2 blocks and stderr is fed back to the agent;
#   - Cursor names it "Shell" and reads a JSON verdict on stdout; exit code 2
#     blocks there too.
#
# Sourced by the guard scripts; not meant to be run on its own.

hook_read() { # reads stdin; sets HOOK_AGENT (empty for any non-shell tool), HOOK_COMMAND and HOOK_CWD
  local input
  input=$(cat)
  case "$(jq -r '.tool_name // empty' <<<"$input")" in
    Bash) HOOK_AGENT=claude ;;
    Shell) HOOK_AGENT=cursor ;;
    *) HOOK_AGENT= ;;
  esac
  HOOK_COMMAND=$(jq -r '.tool_input.command // empty' <<<"$input")
  HOOK_CWD=$(jq -r '.cwd // empty' <<<"$input")
}

hook_allow() {
  if [[ "$HOOK_AGENT" == cursor ]]; then
    echo '{"permission":"allow"}'
  fi
  return 0
}

hook_deny() { # $1 = reason, shown to the agent
  echo "$1" >&2
  if [[ "$HOOK_AGENT" == cursor ]]; then
    jq -cn --arg reason "$1" '{permission: "deny", user_message: $reason, agent_message: $reason}'
  fi
  return 2
}

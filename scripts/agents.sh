#!/usr/bin/env bash
# Which coding agents this machine has: one rule for every installer and report.
#
# Sourced by the install scripts. Run directly, it answers two questions:
#   agents.sh present            the agents present, one per line
#   agents.sh command <agent>    the program that drives that agent, if any
#
# An agent is present when its configuration directory exists or when the
# program that drives it is found:
#   Claude Code  ~/.claude                 claude, on the PATH
#   Codex        ~/.codex (or CODEX_HOME)  codex, on the PATH or embedded in the
#                                          desktop application (CODEX_APP,
#                                          /Applications/ChatGPT.app by default)
#   Cursor       ~/.cursor (or CURSOR_HOME)  none: its plugins are copied
#
# NEO_AGENTS, a space-separated list, replaces that detection: exactly the
# agents it names are present, whatever the machine holds. The --agent options
# of neo and bootstrap.sh set it.

NEO_AGENT_NAMES=(claude codex cursor)

agent_home() { # $1 = agent; prints its configuration directory
  case "$1" in
    claude) echo "$HOME/.claude" ;;
    codex) echo "${CODEX_HOME:-$HOME/.codex}" ;;
    cursor) echo "${CURSOR_HOME:-$HOME/.cursor}" ;;
  esac
}

agent_command() { # $1 = agent; prints the program that drives it, fails when none is found
  local embedded
  case "$1" in
    claude) command -v claude ;;
    codex)
      if command -v codex; then
        return 0
      fi
      embedded="${CODEX_APP:-/Applications/ChatGPT.app}/Contents/Resources/codex-cli/bin/codex"
      [[ -x "$embedded" ]] && echo "$embedded"
      ;;
    *) return 1 ;;
  esac
}

agent_named() { # $1 = name, $2... = names; true when the first is among the others
  local wanted=$1 name
  shift
  for name in "$@"; do
    if [[ "$name" == "$wanted" ]]; then
      return 0
    fi
  done
  return 1
}

agent_present() { # $1 = agent
  if [[ -n "${NEO_AGENTS:-}" ]]; then
    agent_named "$1" $NEO_AGENTS
  else
    [[ -d "$(agent_home "$1")" ]] || agent_command "$1" >/dev/null 2>&1
  fi
}

agents_check() { # fails, naming it, when NEO_AGENTS holds a name that is not an agent
  local name
  for name in ${NEO_AGENTS:-}; do
    if ! agent_named "$name" "${NEO_AGENT_NAMES[@]}"; then
      echo "ERROR  '$name' is not an agent — the agents are: ${NEO_AGENT_NAMES[*]}" >&2
      return 2
    fi
  done
}

agents_take_flags() { # $@ = arguments; exports NEO_AGENTS from the --agent options, leaves the rest in AGENTS_REST
  local named=""
  AGENTS_REST=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --agent)
        if [[ $# -lt 2 ]]; then
          echo "ERROR  --agent needs the name of an agent: ${NEO_AGENT_NAMES[*]}" >&2
          return 2
        fi
        named="$named $2"
        shift 2
        ;;
      --agent=*)
        named="$named ${1#--agent=}"
        shift
        ;;
      *)
        AGENTS_REST+=("$1")
        shift
        ;;
    esac
  done
  if [[ -n "$named" ]]; then
    export NEO_AGENTS="${named# }"
  fi
  agents_check
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  case "${1:-}" in
    present)
      agents_check
      for agent in "${NEO_AGENT_NAMES[@]}"; do
        if agent_present "$agent"; then
          echo "$agent"
        fi
      done
      ;;
    command)
      agent_command "${2:-}"
      ;;
    *)
      echo "Usage: $(basename "$0") present | command <agent>" >&2
      exit 1
      ;;
  esac
fi

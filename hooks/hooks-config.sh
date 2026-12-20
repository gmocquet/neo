#!/usr/bin/env bash
# Register/unregister this repository's hooks in the user-level configuration
# of Claude Code, Codex and Cursor.
#
# Usage: hooks-config.sh add|remove
#
# Each hooks/<name>/hook.json declares one hook: {event, matcher, hook}, where
# "{{HOOK_DIR}}" inside the hook definition expands to the hook's absolute
# directory. Only entries whose command points into this repository are ever
# added or removed — the rest of each file is left untouched.
#
# Target files, each overridable (used by the tests):
#   Claude Code  ~/.claude/settings.json  CLAUDE_SETTINGS_FILE
#   Codex        ~/.codex/hooks.json      CODEX_HOOKS_FILE (or CODEX_HOME)
#   Cursor       ~/.cursor/hooks.json     CURSOR_HOOKS_FILE (or CURSOR_HOME)
#
# add only serves the agents present, as scripts/agents.sh decides it: an
# absent agent is skipped and nothing is created for it. remove covers the
# three agents whatever the agents present.
#
# Claude Code and Codex share one layout: event -> matcher groups -> hooks.
# Cursor uses a flat list of entries per event, camelCase event names, and
# calls the shell tool "Shell" where the other two say "Bash".

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$SCRIPT_DIR/../scripts/agents.sh"
AGENT=
SETTINGS_FILE=

settings_file_for() { # $1 = agent
  case "$1" in
    claude) echo "${CLAUDE_SETTINGS_FILE:-$(agent_home claude)/settings.json}" ;;
    codex) echo "${CODEX_HOOKS_FILE:-$(agent_home codex)/hooks.json}" ;;
    cursor) echo "${CURSOR_HOOKS_FILE:-$(agent_home cursor)/hooks.json}" ;;
  esac
}

ensure_settings_file() {
  if [[ ! -f "$SETTINGS_FILE" ]]; then
    mkdir -p "$(dirname "$SETTINGS_FILE")"
    if [[ "$AGENT" == cursor ]]; then
      echo '{"version": 1, "hooks": {}}' > "$SETTINGS_FILE"
    else
      echo '{}' > "$SETTINGS_FILE"
    fi
    echo "CREATE  $SETTINGS_FILE"
  fi
  if ! jq empty "$SETTINGS_FILE" 2>/dev/null; then
    echo "ERROR  $SETTINGS_FILE is not valid JSON — fix it manually before retrying." >&2
    return 1
  fi
}

write_settings() { # $1 = new JSON content
  local tmp="$SETTINGS_FILE.tmp.$$"
  printf '%s\n' "$1" > "$tmp"
  jq empty "$tmp"
  mv "$tmp" "$SETTINGS_FILE"
}

resolve_hook() { # $1 = hook.json path; prints the hook definition with {{HOOK_DIR}} expanded
  local meta=$1 hook_dir
  hook_dir=$(cd "$(dirname "$meta")" && pwd)
  jq -c --arg dir "$hook_dir" \
    '.hook | walk(if type == "string" then gsub("\\{\\{HOOK_DIR\\}\\}"; $dir) else . end)' "$meta"
}

event_for() { # $1 = event as declared in hook.json
  if [[ "$AGENT" == cursor ]]; then
    awk '{print tolower(substr($0, 1, 1)) substr($0, 2)}' <<<"$1"
  else
    echo "$1"
  fi
}

matcher_for() { # $1 = matcher as declared in hook.json
  if [[ "$AGENT" == cursor ]]; then
    sed 's/Bash/Shell/g' <<<"$1"
  else
    echo "$1"
  fi
}

add_hook() { # $1 = hook.json path
  local meta=$1 event matcher hookdef cmd result
  event=$(event_for "$(jq -re '.event' "$meta")")
  matcher=$(matcher_for "$(jq -re '.matcher' "$meta")")
  hookdef=$(resolve_hook "$meta")
  cmd=$(jq -r '.command' <<<"$hookdef")
  if [[ "$AGENT" == cursor ]]; then
    result=$(jq --arg event "$event" --arg matcher "$matcher" --arg cmd "$cmd" --argjson hookdef "$hookdef" '
      .version //= 1
      | .hooks //= {}
      | .hooks[$event] //= []
      | if any(.hooks[$event][]; .command == $cmd) then .
        else .hooks[$event] += [{command: $cmd, matcher: $matcher} + ($hookdef | with_entries(select(.key == "timeout")))]
        end' "$SETTINGS_FILE")
  else
    result=$(jq --arg event "$event" --arg matcher "$matcher" --arg cmd "$cmd" --argjson hookdef "$hookdef" '
      .hooks //= {}
      | .hooks[$event] //= []
      | if any(.hooks[$event][]; .matcher == $matcher) then
          .hooks[$event] |= map(
            if .matcher == $matcher
            then .hooks = ((.hooks // []) | if any(.[]; .command == $cmd) then . else . + [$hookdef] end)
            else .
            end)
        else
          .hooks[$event] += [{matcher: $matcher, hooks: [$hookdef]}]
        end' "$SETTINGS_FILE")
  fi
  write_settings "$result"
  echo "ADD     $AGENT $event/$matcher -> $cmd"
}

remove_hook() { # $1 = hook.json path
  local meta=$1 event cmd result
  event=$(event_for "$(jq -re '.event' "$meta")")
  cmd=$(resolve_hook "$meta" | jq -r '.command')
  if [[ "$AGENT" == cursor ]]; then
    result=$(jq --arg event "$event" --arg cmd "$cmd" '
      if (.hooks[$event] // null) == null then .
      else
        .hooks[$event] |= map(select(.command != $cmd))
        | (if (.hooks[$event] | length) == 0 then del(.hooks[$event]) else . end)
      end' "$SETTINGS_FILE")
  else
    result=$(jq --arg event "$event" --arg cmd "$cmd" '
      if (.hooks[$event] // null) == null then .
      else
        .hooks[$event] |= map(.hooks = ((.hooks // []) | map(select(.command != $cmd))))
        | .hooks[$event] |= map(select((.hooks | length) > 0))
        | (if (.hooks[$event] | length) == 0 then del(.hooks[$event]) else . end)
        | (if (.hooks | length) == 0 then del(.hooks) else . end)
      end' "$SETTINGS_FILE")
  fi
  write_settings "$result"
  echo "REMOVE  $AGENT $event -> $cmd"
}

main() {
  local action=${1:-}
  if [[ "$action" != "add" && "$action" != "remove" ]]; then
    echo "Usage: $(basename "$0") add|remove" >&2
    return 1
  fi
  if ! command -v jq >/dev/null 2>&1; then
    echo "ERROR  jq is required (brew install jq)." >&2
    return 1
  fi
  agents_check
  local metas=() meta
  for meta in "$SCRIPT_DIR"/*/hook.json; do
    if [[ -f "$meta" ]]; then
      metas+=("$meta")
    fi
  done
  if [[ "${#metas[@]}" -eq 0 ]]; then
    echo "No hook.json found under $SCRIPT_DIR — nothing to do."
    return 0
  fi
  for AGENT in "${NEO_AGENT_NAMES[@]}"; do
    SETTINGS_FILE=$(settings_file_for "$AGENT")
    if [[ "$action" == "remove" && ! -f "$SETTINGS_FILE" ]]; then
      continue
    fi
    if [[ "$action" == "add" ]] && ! agent_present "$AGENT"; then
      echo "SKIP    $AGENT hooks — $AGENT is not installed"
      continue
    fi
    ensure_settings_file
    for meta in "${metas[@]}"; do
      "${action}_hook" "$meta"
    done
  done
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

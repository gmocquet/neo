#!/usr/bin/env bash
# Install/uninstall this repository's plugins for the coding agents present on
# the machine, as scripts/agents.sh decides it; an agent that is not installed
# is skipped.
#
# Usage: plugins-config.sh add|remove
#
# plugins/plugins.json lists the plugins and the agents each one targets. This
# repository is itself the marketplace of the three agents (their marketplace
# files are generated from plugins.json by `make externals`):
#   Claude Code  claude plugin marketplace add <repo> + claude plugin install <name>@<marketplace>
#   Codex        codex plugin marketplace add <repo>  + codex plugin add <name>@<marketplace>
#   Cursor       a copy in ~/.cursor/plugins/local/<name> — Cursor ignores a
#                symlink that leaves that directory, and its CLI cannot install.
#
# The plugin commands run with the program found for the agent: `claude` on the
# PATH; `codex` on the PATH, else the one its desktop application embeds. An
# agent that is present with no program to be found gets no plugin, and says so.
# remove covers the three agents whatever the agents present.
#
# Only what this script installed is ever replaced or removed: a Cursor copy is
# recognised by the marker file written next to it, anything else is left alone
# and reported. NEO_PLUGINS_ROOT overrides the marketplace root and CURSOR_HOME
# the Cursor directory (both used by the tests).

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$SCRIPT_DIR/../scripts/agents.sh"
REPO_ROOT=${NEO_PLUGINS_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}
CONFIG="$REPO_ROOT/plugins/plugins.json"
CURSOR_PLUGINS_DIR="$(agent_home cursor)/plugins/local"
MARKER=.neo-plugin
MARKETPLACE=

plugins_for() { # $1 = agent; prints one plugin name per line
  jq -r --arg agent "$1" '.plugins[] | select(.agents | index($agent)) | .name' "$CONFIG"
}

quiet() { # runs a command, showing its output only when it fails
  local output
  if ! output=$("$@" 2>&1 </dev/null); then
    echo "$output" >&2
    return 1
  fi
}

cli_add() { # $1 = agent, $2 = the install subcommand of its program
  local agent=$1 install=$2 cli name
  if ! agent_present "$agent"; then
    echo "SKIP    $agent plugins — $agent is not installed"
    return 0
  fi
  if ! cli=$(agent_command "$agent"); then
    echo "SKIP    $agent plugins — no '$agent' program was found to install them with"
    return 0
  fi
  quiet "$cli" plugin marketplace add "$REPO_ROOT"
  while read -r name; do
    [[ -n "$name" ]] || continue
    quiet "$cli" plugin "$install" "$name@$MARKETPLACE"
    echo "ADD     $agent $name@$MARKETPLACE"
  done <<<"$(plugins_for "$agent")"
}

cli_remove() { # $1 = agent, $2 = the uninstall subcommand of its program
  local agent=$1 uninstall=$2 cli name
  cli=$(agent_command "$agent") || return 0
  while read -r name; do
    [[ -n "$name" ]] || continue
    if "$cli" plugin "$uninstall" "$name@$MARKETPLACE" >/dev/null 2>&1 </dev/null; then
      echo "REMOVE  $agent $name@$MARKETPLACE"
    fi
  done <<<"$(plugins_for "$agent")"
  "$cli" plugin marketplace remove "$MARKETPLACE" >/dev/null 2>&1 </dev/null || true
}

cursor_add() {
  local name src dst
  if ! agent_present cursor; then
    echo "SKIP    cursor plugins — cursor is not installed"
    return 0
  fi
  while read -r name; do
    [[ -n "$name" ]] || continue
    src="$REPO_ROOT/plugins/external/$name"
    dst="$CURSOR_PLUGINS_DIR/$name"
    if [[ -e "$dst" && ! -f "$dst/$MARKER" ]]; then
      echo "SKIP    $dst was not installed from this repository (remove it to get this one)"
      continue
    fi
    rm -rf "$dst"
    mkdir -p "$CURSOR_PLUGINS_DIR"
    cp -R "$src" "$dst"
    jq -r --arg name "$name" '.plugins[] | select(.name == $name) | .commit' "$CONFIG" > "$dst/$MARKER"
    echo "ADD     cursor $dst"
  done <<<"$(plugins_for cursor)"
}

cursor_remove() {
  local name dst
  while read -r name; do
    [[ -n "$name" ]] || continue
    dst="$CURSOR_PLUGINS_DIR/$name"
    if [[ -f "$dst/$MARKER" ]]; then
      rm -rf "$dst"
      echo "REMOVE  cursor $dst"
    fi
  done <<<"$(plugins_for cursor)"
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
  MARKETPLACE=$(jq -r '.marketplace.name' "$CONFIG")
  # A plugin name becomes a directory that is copied to and removed: refuse
  # anything that could point outside the plugins directories.
  local invalid
  invalid=$(jq -r '.plugins[].name | select(test("^[a-z0-9][a-z0-9._-]*$") | not)' "$CONFIG")
  if [[ -n "$invalid" ]]; then
    echo "ERROR  invalid plugin name in $CONFIG: $invalid — nothing done." >&2
    return 1
  fi
  if [[ "$action" == "add" ]]; then
    cli_add claude install
    cli_add codex add
    cursor_add
  else
    cli_remove claude uninstall
    cli_remove codex remove
    cursor_remove
  fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

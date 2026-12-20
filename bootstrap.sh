#!/usr/bin/env bash
# Install neo on a new computer or in a cloud session, with one command:
#
#   git clone --depth 1 https://github.com/gmocquet/neo.git ~/.neo && ~/.neo/bootstrap.sh
#
# To install a chosen release and stay on it, clone its tag instead:
#
#   git clone --depth 1 --branch v0.3.1 https://github.com/gmocquet/neo.git ~/.neo && ~/.neo/bootstrap.sh
#
# Checks the tools the install relies on, installs the pinned gitleaks when it
# is missing — the no-secrets-on-commit hook blocks every commit without it —
# then installs everything (skills, hooks, plugins) for the agents present.
#
# An agent is present once it has run on the machine or its program is on the
# PATH (see scripts/agents.sh). Where no agent has run yet, name the ones to
# serve, once per agent among claude, codex and cursor:
#
#   ~/.neo/bootstrap.sh --agent claude --agent codex

set -euo pipefail

NEO_HOME=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$NEO_HOME/scripts/agents.sh"

main() {
  local tool missing="" bin_dir
  agents_take_flags "$@"
  if [[ "${#AGENTS_REST[@]}" -gt 0 ]]; then
    echo "ERROR  unknown argument: ${AGENTS_REST[0]}" >&2
    echo "Usage: bootstrap.sh [--agent claude|codex|cursor]..." >&2
    return 2
  fi
  for tool in git make jq; do
    command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
  done
  if [[ -n "$missing" ]]; then
    echo "ERROR  missing required tool(s):$missing — install them, then run this script again." >&2
    echo "       jq matters most: without it the hooks cannot read a tool call and let everything through." >&2
    return 1
  fi

  # A directory already on the PATH when possible, so the hook finds gitleaks.
  bin_dir=/usr/local/bin
  [[ -w "$bin_dir" ]] || bin_dir="$HOME/.local/bin"
  "$NEO_HOME/scripts/install-gitleaks.sh" "$bin_dir"
  if ! command -v gitleaks >/dev/null 2>&1; then
    echo "NOTE    add $bin_dir to your PATH: until then the no-secrets-on-commit hook blocks every commit."
  fi

  make --no-print-directory -C "$NEO_HOME" sync-add
}

main "$@"; exit $?

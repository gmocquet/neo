#!/usr/bin/env bash
# Test suite for .pre-commit-config.yaml. Run: bash pre-commit-config-tests.sh
# Guards one property: the vendored assets are skipped by the formatting hooks
# only, never by the secret scan. Reads the configuration; runs no hook.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
CONFIG="$SCRIPT_DIR/../.pre-commit-config.yaml"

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

hook_block() { # $1 = hook id; prints that hook's settings, comments left out, up to the next hook or repository
  awk -v id="$1" '
    /^ *- (id|repo):/ { inside = ($0 ~ "- id: " id "$") }
    inside && !/^ *#/
  ' "$CONFIG"
}

excludes_vendored() { # $1 = hook id
  hook_block "$1" | grep -qE 'exclude: (\*vendored|&vendored )'
}

no_top_level_exclude() {
  ! grep -qE '^exclude:' "$CONFIG"
}

gitleaks_has_no_exclude() {
  [[ -n "$(hook_block gitleaks)" ]] && ! hook_block gitleaks | grep -q 'exclude'
}

check "no top-level exclude, which would switch the secret scan off" no_top_level_exclude
check "the secret scan excludes nothing"                             gitleaks_has_no_exclude
check "the vendored pattern covers skills and plugins"               grep -qF 'exclude: &vendored ^(skills|plugins)/external/' "$CONFIG"
for hook in check-yaml check-json end-of-file-fixer trailing-whitespace forbid-crlf remove-crlf; do
  check "$hook skips the vendored assets" excludes_vendored "$hook"
done

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

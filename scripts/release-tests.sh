#!/usr/bin/env bash
# Test suite for the release. Run: bash release-tests.sh
# The unit tests of release.py need neither GitHub nor the network. The release
# workflow is then read as text, to check the order of its steps and where its
# credentials can go; nothing is run.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
WORKFLOW="$SCRIPT_DIR/../.github/workflows/release.yml"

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

if (cd "$SCRIPT_DIR" && uv run --quiet python -m unittest test_release.py); then
  echo "PASS  release.py unit tests"
  PASS=$((PASS + 1))
else
  echo "FAIL  release.py unit tests"
  FAIL=$((FAIL + 1))
fi

line_of() { # $1 = text; prints the number of the first line holding it
  grep -nF -- "$1" "$WORKFLOW" | head -1 | cut -d: -f1
}

step() { # $1 = step name; prints that step, up to the next step or job
  awk -v name="$1" '
    /^      - / { inside = ($0 == "      - name: " name) }
    /^  [a-z]+:$/ { inside = 0 }
    inside
  ' "$WORKFLOW"
}

comes_before() { # $1, $2 = texts that must both appear, the first one earlier
  local first second
  first=$(line_of "$1")
  second=$(line_of "$2")
  [[ -n "$first" && -n "$second" && "$first" -lt "$second" ]]
}

holds_no_credential() { # $1 = step name
  [[ -n "$(step "$1")" ]] && ! step "$1" | grep -qE 'NEO_RELEASE_KEY|REPO_SETTINGS_TOKEN|RELEASE_KEY'
}

only_in_step() { # $1 = secret reference, $2 = step name: every use of the secret is inside that step
  local uses
  uses=$(grep -c -- "$1" "$WORKFLOW")
  [[ "$uses" -gt 0 && "$uses" -eq "$(step "$2" | grep -c -- "$1")" ]]
}

every_checkout_drops_its_credentials() {
  [[ "$(grep -c 'uses: actions/checkout@' "$WORKFLOW")" -eq "$(grep -c 'persist-credentials: false' "$WORKFLOW")" ]]
}

never_runs_for_a_pull_request() {
  ! sed -n '/^on:$/,/^permissions:$/p' "$WORKFLOW" | grep -qE 'pull_request'
}

check "the version is computed before the changelog is written" comes_before 'release.py plan' 'release.py changelog'
check "the changelog is written before the release commit"     comes_before 'release.py changelog' 'git commit -m "chore(release)'
check "completed changes are archived before the release commit" comes_before 'release.py archive' 'git commit -m "chore(release)'
check "the tag is created after the release commit"            comes_before 'git commit -m "chore(release)' 'git tag -a'
check "the tag is published with the commit, atomically"       grep -qF 'git push --atomic' "$WORKFLOW"
check "the release commit records its pull request"            grep -qF -- '-m "Pull-Request: #$PR"' "$WORKFLOW"
check "the changelog action holds no credential"               holds_no_credential "Build the changelog section"
check "the archive step holds no credential"                   holds_no_credential "Archive the completed OpenSpec changes"
check "the release key only reaches the publishing step"       only_in_step 'secrets.NEO_RELEASE_KEY }}' "Publish the commit and the tag"
check "the administration token only reaches the key step"     only_in_step 'secrets.REPO_SETTINGS_TOKEN' "Generate the release key"
check "the key file is removed when the step ends"             grep -qF "trap 'rm -f \"\$key\"' EXIT" "$WORKFLOW"
check "every checkout drops its credentials"                   every_checkout_drops_its_credentials
check "the workflow never runs for a pull request"             never_runs_for_a_pull_request
check "the changelog action is pinned to an exact version"     grep -qE 'release-changelog-builder-action@v[0-9]+\.[0-9]+\.[0-9]+$' "$WORKFLOW"
check "key generation and settings apply share one queue"      grep -qE '^      group: repo-settings$' "$WORKFLOW"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

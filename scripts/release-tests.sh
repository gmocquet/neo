#!/usr/bin/env bash
# Test suite for the release. Run: bash release-tests.sh
# The unit tests of release.py need neither GitHub nor the network. The release
# workflow and the archive workflow it calls are then read as text, to check
# the order of the steps and where the credentials can go; nothing is run.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
WORKFLOW="$SCRIPT_DIR/../.github/workflows/release.yml"
ARCHIVE_WORKFLOW="$SCRIPT_DIR/../.github/workflows/workflow-openspec-archive.yml"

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

job() { # $1 = job name; prints that job of the release workflow, up to the next one
  awk -v name="$1" '
    /^  [a-z]+:$/ { inside = ($0 == "  " name ":") }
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

every_checkout_drops_its_credentials() { # $1 = workflow file
  [[ "$(grep -c 'uses: actions/checkout@' "$1")" -eq "$(grep -c 'persist-credentials: false' "$1")" ]]
}

archive_runs_only_in_its_workflow() {
  grep -qF 'release.py archive' "$ARCHIVE_WORKFLOW" && ! grep -qF 'release.py archive' "$WORKFLOW"
}

names_no_secret() { # $1 = workflow file
  ! grep -qE 'secrets[.:]|NEO_RELEASE_KEY|REPO_SETTINGS_TOKEN' "$1"
}

passes_no_secret() { # $1 = job that calls the archive workflow
  job "$1" | grep -qF 'uses: ./.github/workflows/workflow-openspec-archive.yml' && ! job "$1" | grep -q 'secrets'
}

only_starts_when_called() {
  [[ "$(sed -n '/^on:$/,/^permissions:$/p' "$ARCHIVE_WORKFLOW" | grep -E '^  [a-z_]+:$')" == "  workflow_call:" ]]
}

start_from_the_same_commit() {
  local target='ref: ${{ needs.plan.outputs.target }}'
  job openspec | grep -qF "$target" && job release | grep -qF "$target"
}

never_runs_for_a_pull_request() {
  ! sed -n '/^on:$/,/^permissions:$/p' "$WORKFLOW" | grep -qE 'pull_request'
}

check "the version is computed before the changelog is written" comes_before 'release.py plan' 'release.py changelog'
check "the changelog is written before the release commit"     comes_before 'release.py changelog' 'git commit -m "[skip ci] chore(release)'
check "completed changes are archived in a workflow of its own" archive_runs_only_in_its_workflow
check "the release job waits for the archive"                  grep -qE '^    needs: \[plan, openspec\]$' "$WORKFLOW"
check "the archive is applied before the release commit"       comes_before 'git apply --index' 'git commit -m "[skip ci] chore(release)'
check "the archive and the release start from the same commit" start_from_the_same_commit
check "the archive patch only holds OpenSpec files"            grep -qF 'git add -A -- openspec' "$ARCHIVE_WORKFLOW"
check "the tag is created after the release commit"            comes_before 'git commit -m "[skip ci] chore(release)' 'git tag -a'
check "the tag is published with the commit, atomically"       grep -qF 'git push --atomic' "$WORKFLOW"
check "the release commit records its pull request"            grep -qF -- '-m "Pull-Request: #$PR"' "$WORKFLOW"
check "the release commit starts no workflow"                  grep -qF 'git commit -m "[skip ci] chore(release): $VERSION"' "$WORKFLOW"
check "the changelog action holds no credential"               holds_no_credential "Build the changelog section"
check "the archive workflow names no secret"                   names_no_secret "$ARCHIVE_WORKFLOW"
check "the release passes no secret to the archive workflow"   passes_no_secret openspec
check "the archive workflow only starts when it is called"     only_starts_when_called
check "the release key only reaches the publishing step"       only_in_step 'secrets.NEO_RELEASE_KEY }}' "Publish the commit and the tag"
check "the administration token only reaches the key step"     only_in_step 'secrets.REPO_SETTINGS_TOKEN' "Generate the release key"
check "the key file is removed when the step ends"             grep -qF "trap 'rm -f \"\$key\"' EXIT" "$WORKFLOW"
check "every checkout drops its credentials"                   every_checkout_drops_its_credentials "$WORKFLOW"
check "the archive checkout drops its credentials"             every_checkout_drops_its_credentials "$ARCHIVE_WORKFLOW"
check "the workflow never runs for a pull request"             never_runs_for_a_pull_request
check "the changelog action is pinned to an exact version"     grep -qE 'release-changelog-builder-action@v[0-9]+\.[0-9]+\.[0-9]+$' "$WORKFLOW"
check "the upload action is pinned to an exact version"        grep -qE 'actions/upload-artifact@v[0-9]+\.[0-9]+\.[0-9]+$' "$ARCHIVE_WORKFLOW"
check "the download action is pinned to an exact version"      grep -qE 'actions/download-artifact@v[0-9]+\.[0-9]+\.[0-9]+$' "$WORKFLOW"
check "key generation and settings apply share one queue"      grep -qE '^      group: repo-settings$' "$WORKFLOW"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

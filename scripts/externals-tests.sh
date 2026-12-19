#!/usr/bin/env bash
# Test suite for externals.py. Run: bash externals-tests.sh
# The unit tests work on throwaway directories; the final check reads the
# repository to make sure EXTERNALS.md matches the vendored copies.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
FAIL=0

if (cd "$SCRIPT_DIR" && uv run --quiet python -m unittest test_externals.py); then
  echo "PASS  externals.py unit tests"
else
  echo "FAIL  externals.py unit tests"
  FAIL=1
fi

if uv run --quiet --project "$SCRIPT_DIR/.." python "$SCRIPT_DIR/externals.py" check; then
  echo "PASS  EXTERNALS.md matches the vendored copies"
else
  echo "FAIL  EXTERNALS.md does not match the vendored copies"
  FAIL=1
fi

echo "----"
[[ "$FAIL" -eq 0 ]]

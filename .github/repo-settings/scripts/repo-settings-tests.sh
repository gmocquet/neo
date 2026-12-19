#!/usr/bin/env bash
# Test suite for repo_settings.py. Run: bash repo-settings-tests.sh
# GitHub and ssh-keygen are replaced by an in-memory stand-in: the suite reaches
# no network, generates no real key and writes no real secret.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

if (cd "$SCRIPT_DIR" && uv run --quiet --project "$SCRIPT_DIR/.." python -m unittest test_repo_settings.py); then
  echo "PASS  repo_settings.py unit tests"
  echo "----"
else
  echo "FAIL  repo_settings.py unit tests"
  echo "----"
  exit 1
fi

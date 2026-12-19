#!/usr/bin/env bash
# Test suite for install-gitleaks.sh. Run: bash install-gitleaks-tests.sh
# Never downloads anything: curl and uname are replaced by stubs on the PATH,
# and the install directory is a throwaway one.

set -u

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
INSTALLER="$SCRIPT_DIR/install-gitleaks.sh"
TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$TMP_ROOT"' EXIT

PASS=0
FAIL=0

assert_install() { # $1 = test name, $2 = expected exit code, $3 = PATH, $4 = install dir
  local actual
  PATH="$3" bash "$INSTALLER" "$4" >/dev/null 2>"$TMP_ROOT/stderr"
  actual=$?
  if [[ "$actual" -eq "$2" ]]; then
    echo "PASS  $1"
    PASS=$((PASS + 1))
  else
    echo "FAIL  $1 — expected exit $2, got $actual"
    sed 's/^/      stderr: /' "$TMP_ROOT/stderr"
    FAIL=$((FAIL + 1))
  fi
}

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

stub() { # $1 = directory, $2 = command name, $3 = script body
  mkdir -p "$1"
  printf '#!/usr/bin/env bash\n%s\n' "$3" > "$1/$2"
  chmod +x "$1/$2"
}

path_without_gitleaks() {
  local out= dir IFS=:
  for dir in $PATH; do
    [[ -x "$dir/gitleaks" ]] || out=${out:+$out:}$dir
  done
  echo "$out"
}

BASE_PATH=$(path_without_gitleaks)

# 1. gitleaks already on the PATH: nothing is downloaded or installed
PRESENT="$TMP_ROOT/present"
stub "$PRESENT" gitleaks 'echo 8.30.1'
stub "$PRESENT" curl 'echo "curl must not be called" >&2; exit 97'
assert_install "an existing gitleaks is left alone"   0 "$PRESENT:$BASE_PATH" "$TMP_ROOT/out1"
check "an existing gitleaks installs nothing"         test ! -e "$TMP_ROOT/out1"

# 2. a download that does not match the pinned checksum is rejected
TAMPERED="$TMP_ROOT/tampered"
stub "$TAMPERED" curl 'while [[ $# -gt 0 ]]; do [[ "$1" == "-o" ]] && echo tampered > "$2"; shift; done'
assert_install "a checksum mismatch aborts"           1 "$TAMPERED:$BASE_PATH" "$TMP_ROOT/out2"
check "a checksum mismatch installs nothing"          test ! -e "$TMP_ROOT/out2/gitleaks"

# 3. a platform without a pinned build is refused before any download
UNKNOWN="$TMP_ROOT/unknown"
stub "$UNKNOWN" uname 'echo Plan9'
stub "$UNKNOWN" curl 'echo "curl must not be called" >&2; exit 97'
assert_install "an unsupported platform aborts"       1 "$UNKNOWN:$BASE_PATH" "$TMP_ROOT/out3"

echo "----"
echo "$PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]

#!/usr/bin/env bash
# Link/unlink the `neo` command into a directory of the PATH.
#
# Usage: neo-link.sh link|unlink
#
# The target directory defaults to ~/bin and can be overridden with NEO_BIN_DIR
# (used by the tests). It is never created: when it does not exist, nothing is
# installed. Only a symlink pointing at this repository's bin/neo is ever
# refreshed or removed; any other `neo` found there is left untouched.

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SRC="$SCRIPT_DIR/neo"
BIN_DIR=${NEO_BIN_DIR:-$HOME/bin}
DST="$BIN_DIR/neo"

is_ours() {
  [[ -L "$DST" && "$(readlink "$DST")" == "$SRC" ]]
}

link() {
  if [[ ! -d "$BIN_DIR" ]]; then
    echo "SKIP    $BIN_DIR does not exist — run $SRC directly, or set NEO_BIN_DIR to a directory of your PATH"
  elif [[ -e "$DST" ]] && ! is_ours; then
    echo "SKIP    $DST already exists and was not installed from this repository"
  else
    ln -sfn "$SRC" "$DST"
    echo "LINK    $DST -> $SRC"
  fi
}

unlink() {
  if is_ours; then
    rm "$DST"
    echo "UNLINK  $DST"
  fi
}

case "${1:-}" in
  link) link ;;
  unlink) unlink ;;
  *)
    echo "Usage: $(basename "$0") link|unlink" >&2
    exit 1
    ;;
esac

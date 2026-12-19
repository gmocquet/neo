#!/usr/bin/env bash
# Install the pinned gitleaks release when gitleaks is missing (CI runners,
# cloud sessions). The no-secrets-on-commit hook fails closed without it, so a
# machine that lacks gitleaks cannot commit.
#
# Usage: install-gitleaks.sh [install-dir]   (default: ~/.local/bin)
#
# The archive comes from the official GitHub release and is verified against a
# SHA-256 pinned below before anything is installed. Keep VERSION in step with
# the gitleaks rev in .pre-commit-config.yaml.

set -euo pipefail

VERSION=8.30.1
INSTALL_DIR=${1:-$HOME/.local/bin}
TMP_DIR=

checksum_for() { # $1 = platform, as named in the release assets
  case "$1" in
    linux_x64) echo 551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb ;;
    linux_arm64) echo e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080 ;;
    darwin_x64) echo dfe101a4db2255fc85120ac7f3d25e4342c3c20cf749f2c20a18081af1952709 ;;
    darwin_arm64) echo b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5 ;;
    *) return 1 ;;
  esac
}

platform() {
  local os arch
  case "$(uname -s)" in
    Linux) os=linux ;;
    Darwin) os=darwin ;;
    *) return 1 ;;
  esac
  case "$(uname -m)" in
    x86_64 | amd64) arch=x64 ;;
    arm64 | aarch64) arch=arm64 ;;
    *) return 1 ;;
  esac
  echo "${os}_${arch}"
}

sha256_of() { # $1 = file
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

main() {
  if command -v gitleaks >/dev/null 2>&1; then
    echo "gitleaks already installed: $(gitleaks version)"
    return 0
  fi
  local plat sum archive
  if ! plat=$(platform) || ! sum=$(checksum_for "$plat"); then
    echo "ERROR  no pinned gitleaks build for $(uname -s)/$(uname -m) — install it manually." >&2
    return 1
  fi
  archive="gitleaks_${VERSION}_${plat}.tar.gz"
  TMP_DIR=$(mktemp -d)
  trap 'rm -rf "$TMP_DIR"' EXIT
  curl -fsSL --retry 3 -o "$TMP_DIR/$archive" \
    "https://github.com/gitleaks/gitleaks/releases/download/v${VERSION}/${archive}"
  if [[ "$(sha256_of "$TMP_DIR/$archive")" != "$sum" ]]; then
    echo "ERROR  checksum mismatch for $archive — nothing installed." >&2
    return 1
  fi
  tar -xzf "$TMP_DIR/$archive" -C "$TMP_DIR" gitleaks
  mkdir -p "$INSTALL_DIR"
  install -m 0755 "$TMP_DIR/gitleaks" "$INSTALL_DIR/gitleaks"
  echo "INSTALL $INSTALL_DIR/gitleaks ($VERSION)"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

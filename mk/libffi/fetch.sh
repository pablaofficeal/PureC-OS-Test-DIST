#!/bin/sh
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DEST="${LIBFFI_SRC_DIR:-$ROOT/libffi}"
VER="${LIBFFI_VER:-3.8.3}"
SHA256="${LIBFFI_SHA256:-ec4eced49619165c5a18a66b00a0a501250e74eb1b0e7b6547c8beabf95a98e2}"
if [ ! -d "$DEST" ]; then
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/libffi.tar" "https://github.com/libffi/libffi/releases/download/v$VER/libffi-$VER.tar.gz"
  got="$(sha256sum "$tmp/libffi.tar" | cut -d' ' -f1)"
  [ "$got" = "$SHA256" ] || { echo "libffi: SHA-256 mismatch: $got" >&2; exit 1; }
  tar -xzf "$tmp/libffi.tar" -C "$tmp"
  mv "$tmp/libffi-$VER" "$DEST"
fi
echo "libffi $VER" > "$ROOT/mk/libffi/versions.txt"

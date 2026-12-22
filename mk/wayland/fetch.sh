#!/bin/sh
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DEST="${WAYLAND_SRC_DIR:-$ROOT/wayland}"
VER="${WAYLAND_VER:-1.26.0}"
SHA256="${WAYLAND_SHA256:-64176eaa46e4969903e286f8e5ef8331affc17fdf03ac9b58381d2b23162b7a3}"
if [ ! -d "$DEST" ]; then
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/wayland.tar" "https://gitlab.freedesktop.org/wayland/wayland/-/releases/$VER/downloads/wayland-$VER.tar.xz"
  got="$(sha256sum "$tmp/wayland.tar" | cut -d' ' -f1)"
  [ "$got" = "$SHA256" ] || { echo "wayland: SHA-256 mismatch: $got" >&2; exit 1; }
  tar -xJf "$tmp/wayland.tar" -C "$tmp"
  mv "$tmp/wayland-$VER" "$DEST"
fi
echo "wayland $VER" > "$ROOT/mk/wayland/versions.txt"

#!/bin/sh
# Исходники Ladybird на коммите из versions.txt. Обновить: вписать туда новый коммит и запустить ещё раз.
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DEST="${LADYBIRD_SRC_DIR:-$ROOT/ladybird-src}"
REV="$(awk '$1 == "ladybird" { print $2 }' "$ROOT/mk/ladybird/versions.txt")"
[ -d "$DEST/.git" ] || git init -q "$DEST"
[ "$(git -C "$DEST" rev-parse -q --verify HEAD || true)" = "$REV" ] && exit 0
git -C "$DEST" fetch --depth 1 https://github.com/LadybirdBrowser/ladybird.git "$REV"
git -C "$DEST" checkout -q "$REV"

#!/usr/bin/env bash
# Исходники FFmpeg. Сумма снята с архива, у которого проверена подпись ключа релизов
# FCF986EA15E6E293A5644F10B4322F04D67658D8.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
DEST="${FFMPEG_SRC_DIR:-${ROOT}/ffmpeg}"
VER="${FFMPEG_VER:-9.1}"
SHA256="${FFMPEG_SHA256:-1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433}"
if [[ ! -f "${DEST}/configure" ]]; then
    tmp="$(mktemp -d)"
    trap 'rm -rf "${tmp}"' EXIT
    curl -fsSL -o "${tmp}/ffmpeg.tar.xz" "https://ffmpeg.org/releases/ffmpeg-${VER}.tar.xz"
    echo "${SHA256}  ${tmp}/ffmpeg.tar.xz" | sha256sum -c --quiet
    mkdir -p "${DEST}"
    tar -xf "${tmp}/ffmpeg.tar.xz" -C "${DEST}" --strip-components=1
fi
echo "ffmpeg ${VER}" > "${ROOT}/mk/ffmpeg/versions.txt"

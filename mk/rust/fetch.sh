#!/usr/bin/env bash
# Тянем исходники Rust (rustc + std + vendor) в rust/.
# Версия должна совпадать с хостовым rustc: std собирается им же, чужую версию он нахуй пошлёт.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
readonly VERSION=1.100.1
readonly SHA256=0478d9d8c0e462dfc51bc277c77dab80de8f93d83a39ad8f258bf92e6678a5ad
readonly NAME="rustc-${VERSION}-src"
readonly URL="https://static.rust-lang.org/dist/${NAME}.tar.xz"
readonly DEST="${RUST_SRC_DIR:-${ROOT}/rust}"
readonly CACHE="${RUST_FETCH_CACHE:-}"

if [[ -f "${DEST}/library/std/Cargo.toml" && -f "${DEST}/compiler/rustc/Cargo.toml" ]]; then
    echo "rust ${VERSION} sources already present in ${DEST}"
    exit 0
fi

mkdir -p "${ROOT}/bin"
work_dir="$(mktemp -d -p "${ROOT}/bin")"
trap 'rm -rf "${work_dir}"' EXIT

archive="${work_dir}/${NAME}.tar.xz"
if [[ -n "${CACHE}" && -f "${CACHE}/${NAME}.tar.xz" ]]; then
    cp "${CACHE}/${NAME}.tar.xz" "${archive}"
else
    curl --fail --location --retry 3 --output "${archive}" "${URL}"
fi
printf '%s  %s\n' "${SHA256}" "${archive}" | sha256sum --check --status

# LLVM у нас свой (mk/llvm), gcc-бэкенд, доки и тесты не нужны.
tar -xf "${archive}" -C "${work_dir}" \
    --exclude="${NAME}/src/llvm-project" --exclude="${NAME}/src/gcc" \
    --exclude="${NAME}/src/doc" --exclude="${NAME}/tests"
mkdir -p "${DEST}"
cp -a "${work_dir}/${NAME}/." "${DEST}/"

echo "rust ${VERSION} unpacked into ${DEST}"

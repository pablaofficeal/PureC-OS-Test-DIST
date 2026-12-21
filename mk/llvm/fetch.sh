#!/usr/bin/env bash
# Тянем исходники LLVM (llvm + clang + lld одним архивом) в llvm/.
# Архив с релиза на GitHub, сумму сверяем, иначе нахуй.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
readonly VERSION=23.1.8
readonly SHA256=3c29e3e3f31b01df916fabbbf3590bb1901e6e88f96daa1891f9722a33916433
readonly NAME="llvm-project-${VERSION}.src"
readonly URL="https://github.com/llvm/llvm-project/releases/download/llvmorg-${VERSION}/${NAME}.tar.xz"
readonly DEST="${LLVM_SRC_DIR:-${ROOT}/llvm}"
readonly CACHE="${LLVM_FETCH_CACHE:-}"

if [[ -f "${DEST}/llvm/CMakeLists.txt" && -f "${DEST}/clang/CMakeLists.txt" && -f "${DEST}/lld/CMakeLists.txt" ]]; then
    echo "llvm ${VERSION} sources already present in ${DEST}"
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

# Тесты, доки и всякие lldb/flang/mlir нам не нужны, не распаковываем их вообще.
tar -xf "${archive}" -C "${work_dir}" --no-wildcards-match-slash \
    --exclude="${NAME}/*/test" --exclude="${NAME}/*/unittests" --exclude="${NAME}/*/docs" --exclude="${NAME}/libc/benchmarks" --exclude="${NAME}/libc/fuzzing" --exclude="${NAME}/libc/utils" \
    "${NAME}/llvm" "${NAME}/clang" "${NAME}/lld" "${NAME}/cmake" "${NAME}/third-party" \
    "${NAME}/libunwind/include" "${NAME}/libc"
mkdir -p "${DEST}"
cp -a "${work_dir}/${NAME}/." "${DEST}/"

echo "llvm ${VERSION} (llvm, clang, lld) unpacked into ${DEST}"

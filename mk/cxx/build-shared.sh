#!/usr/bin/env bash
# libc++.so.1 и libc++abi.so.1 для динамических программ. Собираем те же библиотеки с -fPIC
# и склеиваем их в .so, раскрутка стека живёт в libunwind.so.1 (build-unwind-so.sh).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export BIN_DIR="${BIN_DIR:-${ROOT}/bin}"
export CXX_BUILD="${BIN_DIR}/cxx-build-pic" CXX_STAGE="${BIN_DIR}/cxx-stage-pic" CXX_PIC_FLAGS=-fPIC
export CXX_THREADS=ON CXX_EXCEPTIONS=ON CXX_LOCALIZATION=ON CXX_WIDE_CHARACTERS=ON CXX_FILESYSTEM=ON CXX_RANDOM_DEVICE=ON
LIB="${BIN_DIR}/lib"

"${ROOT}/mk/cxx/build-unwind-so.sh"
sh "${ROOT}/mk/cxx/build.sh"

link() {
    local name="$1" archive="$2"
    shift 2
    ld.lld -shared --hash-style=sysv --eh-frame-hdr -z noexecstack -z norelro -z defs -soname "${name}" \
        -o "${LIB}/${name}" --whole-archive "${archive}" --no-whole-archive "$@" \
        "${LIB}/libunwind.so.1" "${LIB}/libm.so.6" "${LIB}/libpurec.so.2"
}
link libc++abi.so.1 "${CXX_STAGE}/lib/libc++abi.a"
link libc++.so.1 "${CXX_STAGE}/lib/libc++.a" "${LIB}/libc++abi.so.1"
ls -l "${LIB}"/libc++*.so.1

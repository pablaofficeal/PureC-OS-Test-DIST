#!/usr/bin/env bash
# libunwind.so.1 для динамических программ на C++ и Rust: те же исходники, что в build.sh, но с -fPIC.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
KROOT="${PUREC_ROOT:-$(cd "${ROOT}/.." && pwd)}"
BIN_DIR="${BIN_DIR:-${ROOT}/bin}"
SRC="${CXX_LIBS_DIR:-${ROOT}/cxx-libs}/llvm-project/libunwind"
LIBC="${KROOT}/programs/PureC-OS-Core-Programs/libc"
OBJ="${BIN_DIR}/obj/libunwind-so"
OUT="${BIN_DIR}/lib/libunwind.so.1"

[[ -d "${SRC}" ]] || { echo "LLVM sources missing: run mk/cxx/fetch.sh" >&2; exit 1; }
sh "${ROOT}/mk/cxx/patch.sh"

FLAGS=(--target=x86_64-unknown-elf -D__purec__=1 -m64 -mno-red-zone -fno-stack-protector -fPIC
       -O2 -w -DNDEBUG -D_LIBUNWIND_IS_NATIVE_ONLY -funwind-tables -nostdinc
       -isystem "$(clang --print-resource-dir)/include" -isystem "${LIBC}/include/hosted"
       -I "${SRC}/include")
rm -rf "${OBJ}"
mkdir -p "${OBJ}" "${BIN_DIR}/lib"
for file in UnwindLevel1.c UnwindLevel1-gcc-ext.c Unwind-sjlj.c; do
    clang "${FLAGS[@]}" -std=c99 -fexceptions -c "${SRC}/src/${file}" -o "${OBJ}/${file}.o"
done
for file in UnwindRegistersRestore.S UnwindRegistersSave.S; do
    clang "${FLAGS[@]}" -c "${SRC}/src/${file}" -o "${OBJ}/${file}.o"
done
clang++ "${FLAGS[@]}" -std=c++17 -nostdinc++ -fno-exceptions -fno-rtti \
    -c "${SRC}/src/libunwind.cpp" -o "${OBJ}/libunwind.cpp.o"

ld.lld -shared --hash-style=sysv --eh-frame-hdr -z noexecstack -z norelro -z defs \
    -soname libunwind.so.1 \
    -o "${OUT}" "${OBJ}"/*.o -L"${BIN_DIR}/lib" -l:libpurec.so.2
ln -sf libunwind.so.1 "${BIN_DIR}/lib/libunwind.so"
echo "${OUT}"

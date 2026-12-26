#!/usr/bin/env bash
# Собираем std (core, alloc, std, test, proc_macro) хостовым rustc под x86_64-unknown-purec
# и складываем самодостаточный sysroot в bin/rust-sysroot.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
KERNEL="${PUREC_ROOT:-$(cd "${ROOT}/.." && pwd)}"
BIN="${BIN_DIR:-${ROOT}/bin}"
SRC="${RUST_SRC_DIR:-${ROOT}/rust}"
JOBS="${JOBS:-$(nproc)}"
readonly TARGET=x86_64-unknown-purec
BUILD="${BIN}/rust-build"
SYSROOT="${BIN}/rust-sysroot"
LIBDIR="${SYSROOT}/lib/rustlib/${TARGET}/lib"

mkdir -p "${BUILD}"
SPEC="${BUILD}/${TARGET}.json"
python3 "${ROOT}/mk/rust/gen_target.py" "${SPEC}.new"
# Не трогаем mtime зря, иначе cargo пересоберёт всё нахуй.
cmp -s "${SPEC}.new" "${SPEC}" 2>/dev/null && rm "${SPEC}.new" || mv "${SPEC}.new" "${SPEC}"

# Vendored-крейты cargo считает высеченными в камне и правки в libc не видит. Помогаем пинком.
STAMP="${BUILD}/libc.stamp"
if [[ ! -e "${STAMP}" || -n "$(find "${SRC}"/library/vendor/libc-*/{build.rs,src} -newer "${STAMP}" -print -quit)" ]]; then
    rm -rf "${BUILD}"/target/{,"${TARGET}/"}release/build/libc
    touch "${STAMP}"
fi

# cwd важен: в library/.cargo/config.toml прописан vendor.
cd "${SRC}/library"
RUSTC_BOOTSTRAP=1 \
CARGO_PROFILE_RELEASE_PANIC=unwind \
CARGO_PROFILE_RELEASE_DEBUG=0 \
RUSTFLAGS="-Zunstable-options -Zforce-unstable-if-unmarked -Cembed-bitcode=yes" \
__CARGO_DEFAULT_LIB_METADATA=purec-std \
    cargo build --release --offline --locked -j "${JOBS}" -Zjson-target-spec \
    --manifest-path sysroot/Cargo.toml --target "${SPEC}" --target-dir "${BUILD}/target" \
    --features "panic-unwind backtrace" \
    --message-format=json-render-diagnostics > "${BUILD}/artifacts.json"

rm -rf "${LIBDIR}"
mkdir -p "${LIBDIR}/self-contained"
# Список rlib берём у самого cargo: в каталоге сборки могут валяться старые с другим хешем.
python3 - "${BUILD}/artifacts.json" "${LIBDIR}" "${TARGET}" <<'PY'
import json, shutil, sys
for line in open(sys.argv[1]):
    message = json.loads(line)
    for name in message.get("filenames") or []:
        if name.endswith(".rlib") and f"/{sys.argv[3]}/" in name:
            shutil.copy(name, sys.argv[2])
PY
cp "${BIN}/lib/crt0.o" "${BIN}/lib/libpurec.a" "${BIN}/lib/libpurefs.a" "${BIN}/lib/libm.a" \
   "${BIN}/cxx-stage/lib/libunwind.a" "${LIBDIR}/self-contained/"
cp "${BIN}/lib/crt0-pic.o" "${BIN}/lib/libpurec.so.2" "${BIN}/lib/libm.so.6" "${BIN}/lib/libunwind.so.1" \
   "${LIBDIR}/self-contained/"
cp "${KERNEL}/linker-userspace-cxx.ld" "${LIBDIR}/self-contained/static.ld"
cp "${KERNEL}/linker-userspace-pie-interp.ld" "${LIBDIR}/self-contained/dynamic.ld"
printf '.section .interp,"a",@progbits\n.asciz "/lib/ld-purec.so.1"\n' \
    | clang --target=x86_64-unknown-elf -c -x assembler - -o "${LIBDIR}/self-contained/interp.o"
cp "${SPEC}" "${SYSROOT}/lib/rustlib/${TARGET}.json"
echo "sysroot: ${SYSROOT}"

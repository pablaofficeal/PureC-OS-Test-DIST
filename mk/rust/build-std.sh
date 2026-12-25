#!/usr/bin/env bash
# Собираем std (core, alloc, std, test, proc_macro) хостовым rustc под x86_64-unknown-purec
# и складываем самодостаточный sysroot в bin/rust-sysroot.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
KERNEL="${PUREC_ROOT:-$(cd "${ROOT}/.." && pwd)}"
BIN="${BIN_DIR:-${ROOT}/bin}"
SRC="${RUST_SRC_DIR:-${ROOT}/rust}"
JOBS="${JOBS:-6}"
readonly TARGET=x86_64-unknown-purec
BUILD="${BIN}/rust-build"
SYSROOT="${BIN}/rust-sysroot"
LIBDIR="${SYSROOT}/lib/rustlib/${TARGET}/lib"

mkdir -p "${BUILD}"
SPEC="${BUILD}/${TARGET}.json"
python3 "${ROOT}/mk/rust/gen_target.py" "${KERNEL}/linker-userspace-cxx.ld" "${SPEC}.new"
# Не трогаем mtime зря, иначе cargo пересоберёт всё нахуй.
cmp -s "${SPEC}.new" "${SPEC}" 2>/dev/null && rm "${SPEC}.new" || mv "${SPEC}.new" "${SPEC}"

# cwd важен: в library/.cargo/config.toml прописан vendor.
cd "${SRC}/library"
RUSTC_BOOTSTRAP=1 \
CARGO_PROFILE_RELEASE_PANIC=unwind \
CARGO_PROFILE_RELEASE_DEBUG=0 \
RUSTFLAGS="-Zunstable-options -Zforce-unstable-if-unmarked -Cembed-bitcode=yes" \
__CARGO_DEFAULT_LIB_METADATA=purec-std \
    nice -n 19 cargo build --release --offline --locked -j "${JOBS}" -Zjson-target-spec \
    --manifest-path sysroot/Cargo.toml --target "${SPEC}" --target-dir "${BUILD}/target" \
    --features "panic-unwind backtrace"

rm -rf "${LIBDIR}"
mkdir -p "${LIBDIR}"
cp "${BUILD}/target/${TARGET}/release/deps/"*.rlib "${LIBDIR}/"
cp "${BIN}/lib/crt0.o" "${BIN}/lib/libpurec.a" "${BIN}/lib/libpurefs.a" "${BIN}/lib/libm.a" \
   "${BIN}/cxx-stage/lib/libunwind.a" "${LIBDIR}/"
cp "${SPEC}" "${SYSROOT}/lib/rustlib/${TARGET}/target.json"
echo "sysroot: ${SYSROOT}"

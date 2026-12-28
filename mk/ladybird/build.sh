#!/usr/bin/env bash
# Сборка Ladybird под PureC OS. Сначала fetch.sh и deps.sh.
# build.sh             настроить и собрать всё
# build.sh цель ...    собрать только названное
source "$(dirname "${BASH_SOURCE[0]}")/../sysroot/port.sh"
SRC="${LADYBIRD_SRC_DIR:-${DIST}/ladybird-src}"
BUILD="${PUREC_BIN_DIR}/ladybird-build"
export RUSTUP_TOOLCHAIN=stable RUSTUP_AUTO_INSTALL=0 RUSTC="${DIST}/mk/ladybird/rust/rustc" QT_HOST_PATH="${QT_HOST_PATH:-/usr}"
[[ -f "${BUILD}/build.ninja" ]] || cmake -G Ninja -S "${SRC}" -B "${BUILD}" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_TOOLCHAIN_FILE="${DIST}/mk/sysroot/toolchain-dyn.cmake" -DLAGOM_USE_LINKER=lld \
    -DRUST_TARGET_TRIPLE=x86_64-unknown-purec -DRUST_RUSTC="${DIST}/mk/ladybird/rust/rustc" -DLADYBIRD_CARGO_REPLAY=OFF \
    -DQT_HOST_PATH="${QT_HOST_PATH}" -DQT_HOST_PATH_CMAKE_DIR="${QT_HOST_PATH_CMAKE_DIR:-/usr/lib/cmake}" \
    -DBUILD_TESTING=OFF -DENABLE_JS_JIT=OFF -DENABLE_VAAPI=OFF -DLADYBIRD_ENABLE_CPPTRACE=OFF -DLADYBIRD_ENABLE_UPDATE_CHECK=OFF \
    -DLADYBIRD_ENABLE_CCACHE=OFF -DENABLE_INSTALL_HEADERS=OFF -DLADYBIRD_CACHE_DIR="${WORK}/ladybird-caches"
cmake --build "${BUILD}" -j "${JOBS}" ${@:+--target "$@"}

#!/usr/bin/env bash
# rustc под PureC OS с хоста: rustc-purec.sh [аргументы rustc]
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SYSROOT="${BIN_DIR:-${ROOT}/bin}/rust-sysroot"
RUSTC_BOOTSTRAP=1 exec rustc -Zunstable-options --sysroot "${SYSROOT}" \
    --target "${SYSROOT}/lib/rustlib/x86_64-unknown-purec.json" "$@"

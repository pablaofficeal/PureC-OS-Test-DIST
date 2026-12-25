#!/usr/bin/env bash
# Накатывает purec.patch на rust/ и генерит константы крейта libc из заголовков. Повторный запуск безвреден.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
KERNEL="${PUREC_ROOT:-$(cd "${ROOT}/.." && pwd)}"
SRC="${RUST_SRC_DIR:-${ROOT}/rust}"
HEADERS="${KERNEL}/programs/PureC-OS-Core-Programs/libc/include/hosted"
LIBC="$(echo "${SRC}"/library/vendor/libc-*)"

if [[ ! -f "${LIBC}/src/unix/purec/mod.rs" ]]; then
    patch -d "${SRC}" -p1 --forward --no-backup-if-mismatch < "${ROOT}/mk/rust/purec.patch"
fi
# cargo сверяет суммы vendored-файлов, а libc мы трогали. Пустой список = не проверять.
python3 - "${LIBC}/.cargo-checksum.json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
if data["files"]:
    data["files"] = {}
    json.dump(data, open(sys.argv[1], "w"))
PY
CONSTS="${LIBC}/src/unix/purec/consts.rs"
python3 "${ROOT}/mk/rust/gen_libc_consts.py" "${HEADERS}" "${CONSTS}.new"
cmp -s "${CONSTS}.new" "${CONSTS}" 2>/dev/null && rm "${CONSTS}.new" || mv "${CONSTS}.new" "${CONSTS}"

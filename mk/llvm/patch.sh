#!/bin/sh
# Идемпотентные правки скачанных исходников LLVM под PureC OS (llvm/ не под git).
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SRC="$ROOT/llvm"

# fetch.sh не тянет docs, а lld без docs/CMakeLists.txt не конфигурится.
mkdir -p "$SRC/lld/docs"
[ -f "$SRC/lld/docs/CMakeLists.txt" ] || echo "# docs не распаковываем (см. mk/llvm/fetch.sh)" > "$SRC/lld/docs/CMakeLists.txt"

# У нас нет MNT_LOCAL и statvfs.f_flags: все ФС в PureC локальные (сетевых нет).
F="$SRC/llvm/lib/Support/Unix/Path.inc"
if ! grep -q "__purec__" "$F"; then
  sed -i 's|^  return !!(STATVFS_F_FLAG(Vfs) \& MNT_LOCAL);|#elif defined(__purec__)\n  return true;\n#else\n  return !!(STATVFS_F_FLAG(Vfs) \& MNT_LOCAL);|' "$F"
  # убрать лишний #else перед нашей вставкой (был исходный #else)
  python3 - "$F" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
s=s.replace("  return false;\n#else\n#elif defined(__purec__)","  return false;\n#elif defined(__purec__)")
open(p,'w').write(s)
PY
fi
grep -q "__purec__" "$F" || { echo "mk/llvm/patch.sh: Path.inc не пропатчен" >&2; exit 1; }

# getMainExecutable: путь к себе ищем по argv[0] и PATH, как на OpenBSD/Haiku.
# Без этого clang не знает, где лежит, и при compile+link запускает cc1 как "" -> ENOENT.
if ! grep -q "defined(__HAIKU__) || defined(__purec__)" "$F"; then
  sed -i 's|^#elif defined(__OpenBSD__) \|\| defined(__HAIKU__)$|#elif defined(__OpenBSD__) \|\| defined(__HAIKU__) \|\| defined(__purec__)|' "$F"
  sed -i '128s|^#if defined(__FreeBSD__) |#if defined(__purec__) \|\| defined(__FreeBSD__) |' "$F"
fi
grep -q "defined(__HAIKU__) || defined(__purec__)" "$F" || { echo "mk/llvm/patch.sh: getMainExecutable не пропатчен" >&2; exit 1; }

# Общие куски рецептов динамических библиотек, подключать через source.
# Исходники в ports-src/, сборка в bin/ports-build, готовое в bin/sysroot-dyn/usr.
set -euo pipefail
DIST="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export PUREC_BIN_DIR="${BIN_DIR:-${DIST}/bin}"
SOURCES="${PORTS_SRC_DIR:-${DIST}/ports-src}"
WORK="${PUREC_BIN_DIR}/ports-build"
STAGE="${PUREC_BIN_DIR}/sysroot-dyn"
JOBS="${JOBS:-$(nproc)}"
CROSS_CC="${DIST}/mk/cross/x86_64-purec-dcc"
CROSS_CXX="${DIST}/mk/cross/x86_64-purec-d++"
mkdir -p "${SOURCES}" "${WORK}" "${STAGE}/usr/lib/pkgconfig" "${STAGE}/usr/include"

# source_tar имя-версия url sha256: скачать, сверить, распаковать, наложить mk/ladybird/patches/имя-версия.patch
source_tar() {
    local name="$1" url="$2" sum="$3" dir="${SOURCES}/$1" patch="${DIST}/mk/ladybird/patches/$1.patch"
    [[ -f "${dir}/.purec-ready" ]] && return
    local tmp
    tmp="$(mktemp -d "${SOURCES}/.tmp.XXXXXX")"
    curl -fsSL -o "${tmp}/archive" "${url}"
    echo "${sum}  ${tmp}/archive" | sha256sum -c --quiet
    mkdir "${tmp}/tree"
    tar -xf "${tmp}/archive" -C "${tmp}/tree" --strip-components=1
    [[ ! -f "${patch}" ]] || patch -d "${tmp}/tree" -p1 --no-backup-if-mismatch < "${patch}"
    touch "${tmp}/tree/.purec-ready"
    mv -T "${tmp}/tree" "${dir}"
    rm -r "${tmp}"
}

# source_git имя-версия url коммит [папка ...]: когда архив каждый раз с новой суммой или нужна только часть репозитория
source_git() {
    local name="$1" url="$2" commit="$3" dir="${SOURCES}/$1" patch="${DIST}/mk/ladybird/patches/$1.patch"
    shift 3
    [[ -f "${dir}/.purec-ready" ]] && return
    local tmp
    tmp="$(mktemp -d "${SOURCES}/.tmp.XXXXXX")"
    git init -q "${tmp}"
    [[ $# == 0 ]] || git -C "${tmp}" sparse-checkout set "$@"
    git -C "${tmp}" remote add origin "${url}"
    git -C "${tmp}" fetch -q --depth 1 --filter=blob:none origin "${commit}"
    git -C "${tmp}" checkout -q "${commit}"
    [[ ! -f "${patch}" ]] || patch -d "${tmp}" -p1 --no-backup-if-mismatch < "${patch}"
    touch "${tmp}/.purec-ready"
    mv -T "${tmp}" "${dir}"
}

cmake_port() {
    local name="$1"
    shift
    cmake -G Ninja -S "${PORT_SUBDIR:-${SOURCES}/${name}}" -B "${WORK}/${name}" -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_TOOLCHAIN_FILE="${DIST}/mk/sysroot/toolchain-dyn.cmake" "$@"
    cmake --build "${WORK}/${name}" -j "${JOBS}"
    DESTDIR="${STAGE}" cmake --install "${WORK}/${name}"
}

# autotools_port имя [параметры configure]: для libtool мы linux, правила сборки .so те же
autotools_port() {
    local name="$1" build="${WORK}/$1"
    shift
    mkdir -p "${build}"
    [[ -f "${build}/Makefile" ]] || (cd "${build}" && CC="${CROSS_CC}" CXX="${CROSS_CXX}" AR=llvm-ar RANLIB=llvm-ranlib \
        STRIP=llvm-strip NM=llvm-nm CPPFLAGS="-isystem ${STAGE}/usr/include" \
        LDFLAGS="-L${STAGE}/usr/lib -Wl,-rpath-link,${STAGE}/usr/lib" PKG_CONFIG_LIBDIR="${STAGE}/usr/lib/pkgconfig" \
        "${SOURCES}/${name}/configure" --build=x86_64-pc-linux-gnu --host=x86_64-purec-linux-gnu \
        --prefix=/usr --libdir=/usr/lib "$@")
    make -C "${build}" -j "${JOBS}"
    make -C "${build}" install DESTDIR="${STAGE}"
    find "${STAGE}/usr/lib" -name '*.la' -delete
}

meson_port() {
    local name="$1" cross="${WORK}/cross-dyn.ini"
    shift
    sed -e "s#@DIST@#${DIST}#g" -e "s#@STAGE@#${STAGE}#g" "${DIST}/mk/sysroot/cross-dyn.ini.in" > "${cross}"
    [[ -f "${WORK}/${name}/build.ninja" ]] || meson setup "${WORK}/${name}" "${SOURCES}/${name}" --cross-file "${cross}" \
        --prefix=/usr --libdir=lib --buildtype=release -Ddefault_library=shared "$@"
    ninja -C "${WORK}/${name}" -j "${JOBS}"
    DESTDIR="${STAGE}" meson install -C "${WORK}/${name}" --quiet
}

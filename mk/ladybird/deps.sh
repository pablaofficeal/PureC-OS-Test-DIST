#!/usr/bin/env bash
# Динамические зависимости Ladybird. Версии взяты из его vcpkg.json.
# deps.sh             собрать всё по порядку
# deps.sh имя ...     собрать только названное
source "$(dirname "${BASH_SOURCE[0]}")/../sysroot/port.sh"

ALL=(zlib brotli png expat freetype icu harfbuzz fontconfig)

build_zlib() {
    make -C "${DIST}/mk/zlib" BIN_DIR="${PUREC_BIN_DIR}"
    cp -a "${PUREC_BIN_DIR}/zlib-stage/usr/." "${STAGE}/usr/"
    printf 'prefix=/usr\n\nName: zlib\nDescription: zlib compression library\nVersion: 1.3.1\nLibs: -L${prefix}/lib -lz\nCflags: -I${prefix}/include\n' \
        > "${STAGE}/usr/lib/pkgconfig/zlib.pc"
}

build_brotli() {
    source_tar brotli-1.2.1 https://github.com/google/brotli/archive/refs/tags/v1.2.1.tar.gz \
        98d35d11a78dc453aebb7d10c3748f3f73ff78c8267c0dc697b8631f67bf7e8f
    cmake_port brotli-1.2.1 -DBROTLI_BUILD_TOOLS=OFF -DBROTLI_DISABLE_TESTS=ON
}

build_png() {
    source_tar libpng-1.6.59 https://github.com/pnggroup/libpng/archive/refs/tags/v1.6.59.tar.gz \
        2540302a1844ad2b2b501977abecfa850f265f97b78f065a712ab4074a89f5b5
    cmake_port libpng-1.6.59 -DPNG_STATIC=OFF -DPNG_TESTS=OFF -DPNG_TOOLS=OFF -DPNG_FRAMEWORK=OFF
}

build_expat() {
    source_tar expat-2.11.0 https://github.com/libexpat/libexpat/releases/download/R_2_11_0/expat-2.11.0.tar.xz \
        61e7614b602201c28a189dafee78f5bceaee192bbde46a930752ff09cf5542fa
    cmake_port expat-2.11.0 -DEXPAT_BUILD_TOOLS=OFF -DEXPAT_BUILD_EXAMPLES=OFF -DEXPAT_BUILD_TESTS=OFF -DEXPAT_BUILD_DOCS=OFF
}

build_freetype() {
    source_tar freetype-2.13.3 https://gitlab.freedesktop.org/freetype/freetype/-/archive/VER-2-13-3/freetype-VER-2-13-3.tar.gz \
        bc5c898e4756d373e0d991bab053036c5eb2aa7c0d5c67e8662ddc6da40c4103
    cmake_port freetype-2.13.3 -DFT_REQUIRE_ZLIB=ON -DFT_REQUIRE_PNG=ON -DFT_REQUIRE_BROTLI=ON \
        -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BZIP2=ON
}

build_icu() {
    source_tar icu-78.3 https://github.com/unicode-org/icu/releases/download/release-78.3/icu4c-78.3-sources.tgz \
        3a2e7a47604ba702f345878308e6fefeca612ee895cf4a5f222e7955fabfe0c0
    local host="${WORK}/icu-78.3-host" build="${WORK}/icu-78.3"
    mkdir -p "${host}" "${build}"
    [[ -f "${host}/Makefile" ]] || (cd "${host}" && CC=clang CXX=clang++ "${SOURCES}/icu-78.3/source/configure" \
        --disable-tests --disable-samples --disable-extras)
    make -C "${host}" -j "${JOBS}"
    # Про PureC ICU не знает, а правила сборки .so у нас те же, что у Linux.
    [[ -f "${build}/Makefile" ]] || (cd "${build}" && CC="${CROSS_CC}" CXX="${CROSS_CXX}" AR=llvm-ar RANLIB=llvm-ranlib \
        icu_cv_host_frag=mh-linux "${SOURCES}/icu-78.3/source/configure" --host=x86_64-unknown-elf \
        --with-cross-build="${host}" --prefix=/usr --libdir=/usr/lib --enable-shared --disable-static \
        --disable-tests --disable-samples --disable-extras --disable-icuio --with-data-packaging=library)
    make -C "${build}" -j "${JOBS}"
    make -C "${build}" install DESTDIR="${STAGE}"
}

build_harfbuzz() {
    source_tar harfbuzz-10.2.0 https://github.com/harfbuzz/harfbuzz/archive/10.2.0.tar.gz \
        11749926914fd488e08e744538f19329332487a6243eec39ef3c63efa154a578
    meson_port harfbuzz-10.2.0 -Dfreetype=enabled -Dicu=enabled -Dglib=disabled -Dgobject=disabled -Dcairo=disabled \
        -Dchafa=disabled -Dtests=disabled -Ddocs=disabled -Dbenchmark=disabled -Dintrospection=disabled -Dutilities=disabled
}

build_fontconfig() {
    source_tar fontconfig-2.17.1 https://gitlab.freedesktop.org/fontconfig/fontconfig/-/archive/2.17.1/fontconfig-2.17.1.tar.gz \
        82e73b26adad651b236e5f5d4b3074daf8ff0910188808496326bd3449e5261d
    meson_port fontconfig-2.17.1 --sysconfdir=/etc --localstatedir=/var -Ddoc=disabled -Dtests=disabled -Dtools=enabled \
        -Dcache-build=disabled -Dnls=disabled -Dxml-backend=expat -Ddefault-fonts-dirs=/usr/share/fonts
}

for port in "${@:-${ALL[@]}}"; do
    echo "== ${port}"
    "build_${port}"
done

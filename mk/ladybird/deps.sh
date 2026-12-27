#!/usr/bin/env bash
# Динамические зависимости Ladybird. Версии взяты из его vcpkg.json.
# deps.sh             собрать всё по порядку
# deps.sh имя ...     собрать только названное
source "$(dirname "${BASH_SOURCE[0]}")/../sysroot/port.sh"

ALL=(zlib brotli png expat freetype icu harfbuzz fontconfig
     zstd jpeg webp dav1d avif opus sqlite simdutf fastfloat zmij wuffs nghttp2 psl openssl curl skia)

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

build_zstd() {
    source_tar zstd-1.6.0 https://github.com/facebook/zstd/archive/v1.6.0.tar.gz \
        289bb207935e5b4f241239f9832e665fa6b9636c3f87f479e125371e13842b8e
    PORT_SUBDIR="${SOURCES}/zstd-1.6.0/build/cmake" cmake_port zstd-1.6.0 -DZSTD_BUILD_PROGRAMS=OFF -DZSTD_BUILD_STATIC=OFF -DZSTD_BUILD_TESTS=OFF
}

build_jpeg() {
    source_tar libjpeg-turbo-3.2.1 https://github.com/libjpeg-turbo/libjpeg-turbo/archive/3.2.1.tar.gz \
        6f5819c51649bce2571a23b1b0cd41eae2f57fc3f8908c7ec9e7047efb65ca13
    cmake_port libjpeg-turbo-3.2.1 -DENABLE_STATIC=OFF -DWITH_TOOLS=OFF -DWITH_TESTS=OFF -DREQUIRE_SIMD=ON
}

build_webp() {
    source_tar libwebp-1.6.0 https://github.com/webmproject/libwebp/archive/v1.6.0.tar.gz \
        93a852c2b3efafee3723efd4636de855b46f9fe1efddd607e1f42f60fc8f2136
    cmake_port libwebp-1.6.0 -DWEBP_BUILD_ANIM_UTILS=OFF -DWEBP_BUILD_CWEBP=OFF -DWEBP_BUILD_DWEBP=OFF -DWEBP_BUILD_GIF2WEBP=OFF \
        -DWEBP_BUILD_IMG2WEBP=OFF -DWEBP_BUILD_VWEBP=OFF -DWEBP_BUILD_WEBPINFO=OFF -DWEBP_BUILD_WEBPMUX=OFF -DWEBP_BUILD_EXTRAS=OFF
}

build_dav1d() {
    source_tar dav1d-1.5.4 https://github.com/videolan/dav1d/archive/1.5.4.tar.gz \
        a1d5b63d2d38ec9bd03acf643caa51fa22edd1e89c5a109c4807717216bbec07
    meson_port dav1d-1.5.4 -Denable_tools=false -Denable_tests=false
}

build_avif() {
    source_tar libavif-1.4.2 https://github.com/AOMediaCodec/libavif/archive/v1.4.2.tar.gz \
        2b645287340ba5a631d268b551dc2d72bd73ac33335962dd36dcdb6d8366921d
    cmake_port libavif-1.4.2 -DAVIF_CODEC_DAV1D=SYSTEM -DAVIF_LIBYUV=OFF -DAVIF_BUILD_APPS=OFF -DAVIF_BUILD_TESTS=OFF
}

build_opus() {
    source_tar opus-1.6.1 https://github.com/xiph/opus/archive/v1.6.1.tar.gz \
        bf0b97ec7a65890b8db90ef94c4d6c18de12584c3085031953a10986f5917745
    cmake_port opus-1.6.1 -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF -DOPUS_STACK_PROTECTOR=OFF -DOPUS_FORTIFY_SOURCE=OFF -DOPUS_X86_MAY_HAVE_AVX2=OFF
}

build_sqlite() {
    source_tar sqlite3-3.54.1 https://sqlite.org/2026/sqlite-autoconf-3540100.tar.gz \
        926ef8d3eab93fbf6e06011901273eec076b25594a4e1cdadd50c987f4f6d64e
    local src="${SOURCES}/sqlite3-3.54.1"
    "${CROSS_CC}" -O2 -shared -Wl,-soname,libsqlite3.so.0 -DSQLITE_THREADSAFE=1 -DSQLITE_ENABLE_FTS5 -DSQLITE_ENABLE_COLUMN_METADATA \
        -DSQLITE_OMIT_LOAD_EXTENSION -DSQLITE_OMIT_WAL "${src}/sqlite3.c" -o "${STAGE}/usr/lib/libsqlite3.so.0"
    ln -sf libsqlite3.so.0 "${STAGE}/usr/lib/libsqlite3.so"
    cp "${src}/sqlite3.h" "${src}/sqlite3ext.h" "${STAGE}/usr/include/"
    printf 'prefix=/usr\n\nName: SQLite\nDescription: SQL database engine\nVersion: 3.54.1\nLibs: -L${prefix}/lib -lsqlite3\nCflags: -I${prefix}/include\n' \
        > "${STAGE}/usr/lib/pkgconfig/sqlite3.pc"
}

build_simdutf() {
    source_tar simdutf-9.5.0 https://github.com/simdutf/simdutf/archive/v9.5.0.tar.gz \
        833a71de6224a3370e7116af1a2c2e666a6a9efe63c41198e6197f7e047674b3
    cmake_port simdutf-9.5.0 -DSIMDUTF_TESTS=OFF -DSIMDUTF_TOOLS=OFF -DSIMDUTF_ICONV=OFF
}

build_fastfloat() {
    source_tar fast-float-8.3.3 https://github.com/fastfloat/fast_float/archive/v8.3.3.tar.gz \
        4dd695f051893c8218faf2ed9871fa4a4990aa6aee2d3190ed7bfa2e83092245
    cmake_port fast-float-8.3.3
}

build_zmij() {
    source_tar zmij-1.2 https://github.com/vitaut/zmij/archive/v1.2.tar.gz \
        13e11c9309fab358d5b6f656050e4f3efa1d20ecf15958ae9055382d07b0268f
    cmake_port zmij-1.2 -DZMIJ_TEST=OFF
}

build_wuffs() {
    source_tar wuffs-0.3.5 https://github.com/google/wuffs-mirror-release-c/archive/refs/tags/v0.3.5.tar.gz \
        bbf18c23f17f335ded7274e9fcfcf9b625226f1e6b3b2943992cf63033bbcda4
    install -D -m 644 "${SOURCES}/wuffs-0.3.5/release/c/wuffs-v0.3.c" "${STAGE}/usr/include/wuffs/wuffs-v0.3.c"
}

build_nghttp2() {
    source_tar nghttp2-1.71.0 https://github.com/nghttp2/nghttp2/archive/v1.71.0.tar.gz \
        81c3702fdaee37145c875cb6d1288698e4f755558341fc85335d9750fb718f33
    cmake_port nghttp2-1.71.0 -DENABLE_LIB_ONLY=ON -DBUILD_TESTING=OFF -DBUILD_STATIC_LIBS=OFF -DENABLE_DOC=OFF
}

build_psl() {
    source_tar libpsl-0.23.3 https://github.com/rockdaboot/libpsl/releases/download/0.23.3/libpsl-0.23.3.tar.gz \
        93941f85a1e7bd593fa94f299233cb5dfc91cd144fd9a78a6ceb75001c5b03be
    meson_port libpsl-0.23.3 -Druntime=libicu -Dbuiltin=true -Dtests=false -Ddocs=false
}

build_openssl() {
    source_tar openssl-3.6.5 https://github.com/openssl/openssl/archive/openssl-3.6.5.tar.gz \
        f3091b7ccb41a11d877b7406b7afc9dd9c5003d299c6bb33cff882127bc06c91
    local build="${WORK}/openssl-3.6.5"
    mkdir -p "${build}"
    [[ -f "${build}/Makefile" ]] || (cd "${build}" && PUREC_CROSS_CC="${CROSS_CC}" "${SOURCES}/openssl-3.6.5/Configure" \
        purec-x86_64-shared --config="${DIST}/mk/ladybird/openssl-purec.conf" shared no-module no-dso no-async no-ktls \
        no-tests no-docs no-apps no-uplink no-secure-memory --prefix=/usr --openssldir=/etc/ssl --libdir=lib)
    make -C "${build}" -j "${JOBS}" build_libs
    make -C "${build}" install_dev DESTDIR="${STAGE}"
}

build_curl() {
    source_tar curl-8.24.0 https://github.com/curl/curl/archive/curl-8_24_0.tar.gz \
        889729e3d720d3d50aecc11a7f28ad9a84d7eb32fa548e78f212640ac47f4932
    cmake_port curl-8.24.0 -DBUILD_CURL_EXE=OFF -DBUILD_STATIC_LIBS=OFF -DBUILD_TESTING=OFF -DBUILD_LIBCURL_DOCS=OFF \
        -DBUILD_MISC_DOCS=OFF -DENABLE_CURL_MANUAL=OFF -DCURL_USE_OPENSSL=ON -DUSE_NGHTTP2=ON -DCURL_BROTLI=ON -DCURL_ZSTD=ON \
        -DCURL_USE_LIBPSL=ON -DCURL_USE_LIBSSH2=OFF -DUSE_LIBIDN2=OFF -DENABLE_THREADED_RESOLVER=ON -DCURL_DISABLE_LDAP=ON \
        -DCURL_CA_BUNDLE=/etc/ssl/cert.pem -DCURL_CA_PATH=none
}

build_skia() {
    source_tar skia-148 https://github.com/google/skia/archive/e7c90ecca9444fe09598f1630ab7cee2c0ee027a.tar.gz \
        7b5158952ebc4e2ce8de19f036b7613e266705003469579d9e98070ead62fc3b
    local build="${WORK}/skia-148" inc="${STAGE}/usr/include" lib="${STAGE}/usr/lib"
    local gn="${GN:-$(command -v gn || echo "${PUREC_BIN_DIR}/host-tools/usr/bin/gn")}"
    # Для GN мы linux: про PureC он не знает, а исходники смотрят на __unix__. GPU нет, картинки Ladybird декодирует сам.
    "${gn}" gen "${build}" --root="${SOURCES}/skia-148" --args="
        target_os=\"linux\" target_cpu=\"x64\" is_official_build=true is_component_build=true
        cc=\"${CROSS_CC}\" cxx=\"${CROSS_CXX}\" ar=\"$(command -v llvm-ar)\"
        extra_cflags=[\"-isystem\",\"${inc}\",\"-isystem\",\"${inc}/freetype2\",\"-isystem\",\"${inc}/harfbuzz\"]
        extra_ldflags=[\"-L${lib}\",\"-Wl,-rpath-link,${lib}\"]
        skia_system_freetype2_include_path=\"${inc}/freetype2\"
        skia_enable_tools=false skia_enable_pdf=false skia_enable_android_utils=false skia_enable_graphite=false
        skia_use_gl=false skia_use_egl=false skia_use_x11=false skia_use_vulkan=false skia_use_perfetto=false
        skia_use_freetype=true skia_use_fontconfig=true skia_use_harfbuzz=true skia_use_icu=true skia_use_system_icu=true
        skia_use_wuffs=false skia_use_piex=false skia_use_dng_sdk=false skia_use_libavif=false
        skia_use_libjpeg_turbo_decode=false skia_use_libjpeg_turbo_encode=false skia_use_no_jpeg_encode=true
        skia_use_libpng_decode=false skia_use_libpng_encode=false skia_use_no_png_encode=true
        skia_use_libwebp_decode=false skia_use_libwebp_encode=false skia_use_no_webp_encode=true"
    ninja -C "${build}" -j "${JOBS}" :skia :modules
}

for port in "${@:-${ALL[@]}}"; do
    echo "== ${port}"
    "build_${port}"
done

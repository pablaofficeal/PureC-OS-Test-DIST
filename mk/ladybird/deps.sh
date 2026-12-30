#!/usr/bin/env bash
# Динамические зависимости Ladybird. Версии взяты из его vcpkg.json.
# deps.sh             собрать всё по порядку
# deps.sh имя ...     собрать только названное
source "$(dirname "${BASH_SOURCE[0]}")/../sysroot/port.sh"

ALL=(zlib brotli png expat freetype icu harfbuzz fontconfig
     zstd jpeg webp dav1d avif opus sqlite simdutf fastfloat zmij wuffs nghttp2 psl openssl nghttp3 ngtcp2 curl
     ncurses libedit yuv vpx ffmpeg sdl3 llvmlibc pdfjs skia qt)

build_zlib() {
    source_tar zlib-1.4 https://github.com/madler/zlib/archive/v1.4.tar.gz \
        4331355048e286908260fdbeaa0b8cf75ceaf2907c75855a093a6487c7032aaa
    cmake_port zlib-1.4 -DZLIB_BUILD_TESTING=OFF -DZLIB_BUILD_SHARED=ON -DZLIB_BUILD_STATIC=OFF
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

build_nghttp3() {
    source_tar nghttp3-1.19.0 https://github.com/ngtcp2/nghttp3/releases/download/v1.19.0/nghttp3-1.19.0.tar.xz \
        228e17f5cc3d4de7bfced9912bd09de30e7f45741cc47503cf88d3fa9209e155
    cmake_port nghttp3-1.19.0 -DENABLE_LIB_ONLY=ON -DBUILD_TESTING=OFF -DENABLE_STATIC_LIB=OFF -DENABLE_SHARED_LIB=ON
}

build_ngtcp2() {
    source_tar ngtcp2-1.26.0 https://github.com/ngtcp2/ngtcp2/releases/download/v1.26.0/ngtcp2-1.26.0.tar.xz \
        7804aa0fa1c39942ba322a90805824c37231f7675b08d0c3cc4332858a7b085e
    cmake_port ngtcp2-1.26.0 -DENABLE_LIB_ONLY=ON -DENABLE_OPENSSL=ON -DBUILD_TESTING=OFF -DENABLE_STATIC_LIB=OFF -DENABLE_SHARED_LIB=ON \
        -DCMAKE_DISABLE_FIND_PACKAGE_Libev=ON -DCMAKE_DISABLE_FIND_PACKAGE_Libnghttp3=ON
}

build_curl() {
    source_tar curl-8.24.0 https://github.com/curl/curl/archive/curl-8_24_0.tar.gz \
        889729e3d720d3d50aecc11a7f28ad9a84d7eb32fa548e78f212640ac47f4932
    cmake_port curl-8.24.0 -DBUILD_CURL_EXE=OFF -DBUILD_STATIC_LIBS=OFF -DBUILD_TESTING=OFF -DBUILD_LIBCURL_DOCS=OFF \
        -DBUILD_MISC_DOCS=OFF -DENABLE_CURL_MANUAL=OFF -DCURL_USE_OPENSSL=ON -DUSE_NGHTTP2=ON -DUSE_NGTCP2=ON -DCURL_BROTLI=ON -DCURL_ZSTD=ON \
        -DCURL_USE_LIBPSL=ON -DCURL_USE_LIBSSH2=OFF -DUSE_LIBIDN2=OFF -DENABLE_THREADED_RESOLVER=ON -DCURL_DISABLE_LDAP=ON \
        -DCURL_CA_BUNDLE=/etc/ssl/cert.pem -DCURL_CA_PATH=none
}

build_ncurses() {
    source_tar ncurses-6.5 https://invisible-mirror.net/archives/ncurses/ncurses-6.5.tar.gz \
        136d91bc269a9a5785e5f9e980bc76ab57428f604ce3e5a5a90cebc767971cc6
    # Описания наших терминалов вшиты в библиотеку, база terminfo в системе не нужна.
    CFLAGS="-O2 -std=c17" autotools_port ncurses-6.5 --with-shared --without-normal --without-debug --without-cxx-binding --without-ada \
        --without-manpages --without-progs --without-tack --without-tests --enable-widec --with-termlib=tinfo --disable-db-install \
        --with-fallbacks=xterm-256color,xterm,linux,vt100 --with-default-terminfo-dir=/usr/share/terminfo --with-build-cc=clang \
        --disable-rpath-hack --disable-pkg-ldflags --enable-pc-files --with-pkg-config-libdir=/usr/lib/pkgconfig --disable-stripping
}

build_libedit() {
    source_tar libedit-20240808 https://thrysoee.dk/editline/libedit-20240808-3.1.tar.gz \
        5f0573349d77c4a48967191cdd6634dd7aa5f6398c6a57fe037cc02696d6099f
    LIBS=-ltinfo autotools_port libedit-20240808 --enable-shared --disable-static --disable-examples
}

build_yuv() {
    source_git libyuv-1916 https://chromium.googlesource.com/libyuv/libyuv d98915a654d3564e4802a0004add46221c4e4348
    cmake_port libyuv-1916 -DBUILD_TOOLS=OFF -DUNIT_TEST=OFF
    printf 'include(CMakeFindDependencyMacro)\nfind_dependency(JPEG)\ninclude("${CMAKE_CURRENT_LIST_DIR}/libyuv-targets.cmake")\n' \
        > "${STAGE}/usr/share/libyuv/libyuv-config.cmake"
}

build_vpx() {
    source_tar libvpx-1.16.0 https://github.com/webmproject/libvpx/archive/v1.16.0.tar.gz \
        7a479a3c66b9f5d5542a4c6a1b7d3768a983b1e5c14c60a9396edc9b649e015c
    local build="${WORK}/libvpx-1.16.0"
    mkdir -p "${build}"
    [[ -f "${build}/config.mk" ]] || (cd "${build}" && CC="${CROSS_CC}" CXX="${CROSS_CXX}" LD="${CROSS_CC}" AR=llvm-ar STRIP=llvm-strip \
        "${SOURCES}/libvpx-1.16.0/configure" --target=x86_64-linux-gcc --as=nasm --prefix=/usr --libdir=/usr/lib --enable-shared \
        --disable-static --enable-pic --disable-examples --disable-tools --disable-docs --disable-unit-tests)
    make -C "${build}" -j "${JOBS}"
    make -C "${build}" install DESTDIR="${STAGE}"
}

build_ffmpeg() {
    "${DIST}/mk/ffmpeg/fetch.sh"
    local build="${WORK}/ffmpeg-ladybird"
    mkdir -p "${build}"
    [[ -f "${build}/ffbuild/config.mak" ]] || (cd "${build}" && PKG_CONFIG_LIBDIR="${STAGE}/usr/lib/pkgconfig" \
        PKG_CONFIG_SYSROOT_DIR="${STAGE}" "${DIST}/ffmpeg/configure" --prefix=/usr --libdir=/usr/lib --shlibdir=/usr/lib \
        --build-suffix=-ladybird --enable-cross-compile --arch=x86_64 --target-os=none --cc="${CROSS_CC}" --ld="${CROSS_CC}" \
        --pkg-config=pkg-config --host-cc=cc --ar=llvm-ar --ranlib=llvm-ranlib --nm=llvm-nm --strip=llvm-strip --x86asmexe=nasm \
        --enable-shared --disable-static --enable-pic --enable-pthreads --enable-runtime-cpudetect --disable-autodetect \
        --disable-doc --disable-debug --disable-programs --disable-avdevice --disable-avformat --disable-avfilter --disable-swscale \
        --disable-everything --disable-network --enable-zlib --enable-libdav1d --enable-libopus --enable-libvpx \
        --enable-decoder=vp8,vp9,libdav1d,theora,vorbis,opus,flac,mp3float,pcm_u8,pcm_s16le,pcm_s24le,pcm_s32le,pcm_f32le,pcm_alaw,pcm_mulaw \
        --enable-parser=vp8,vp9,av1,mpegaudio --enable-encoder=libopus,libvpx_vp8 \
        --extra-cflags="-isystem ${STAGE}/usr/include" --extra-ldflags="-L${STAGE}/usr/lib -Wl,-rpath-link,${STAGE}/usr/lib")
    make -C "${build}" -j "${JOBS}"
    make -C "${build}" install DESTDIR="${STAGE}"
}

# Ladybird берёт из SDL3 только геймпады, поэтому видео, звук и рендер выключены.
build_sdl3() {
    source_tar SDL3-3.4.20 https://github.com/libsdl-org/SDL/archive/release-3.4.20.tar.gz \
        5cb56d4223a41283f3c2baf6f1263fba171692409ae405a50417a7c8e7e28deb
    cmake_port SDL3-3.4.20 -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_TEST_LIBRARY=OFF -DSDL_EXAMPLES=OFF \
        -DSDL_INSTALL=ON -DSDL_INSTALL_DOCS=OFF -DSDL_UNINSTALL=OFF -DSDL_PTHREADS=ON -DSDL_VIDEO=OFF -DSDL_AUDIO=OFF -DSDL_RENDER=OFF \
        -DSDL_GPU=OFF -DSDL_CAMERA=OFF -DSDL_HAPTIC=OFF -DSDL_SENSOR=OFF -DSDL_DIALOG=OFF -DSDL_TRAY=OFF -DSDL_JOYSTICK=ON -DSDL_HIDAPI=OFF -DSDL_UNIX_CONSOLE_BUILD=ON \
        -DSDL_LIBUDEV=OFF -DSDL_DBUS=OFF -DSDL_IBUS=OFF -DSDL_LIBURING=OFF -DSDL_AVX=OFF -DSDL_AVX2=OFF -DSDL_AVX512F=OFF
}

# Из LLVM libc нужны только заголовки: математика там целиком в них.
build_llvmlibc() {
    source_git llvm-libc-e5416942 https://github.com/llvm/llvm-project.git e54169423e7ee5d8b41c2f1b6f7a59000c901ee0 libc
    mkdir -p "${STAGE}/usr/include/llvm-libc"
    (cd "${SOURCES}/llvm-libc-e5416942/libc" && find hdr include shared src/__support src/string/memory_utils -name '*.h' \
        -exec cp --parents -t "${STAGE}/usr/include/llvm-libc" {} +)
}

build_pdfjs() {
    local dir="${SOURCES}/pdfjs-6.5.438" out="${STAGE}/usr/share/pdfjs"
    if [[ ! -f "${dir}/.purec-ready" ]]; then
        local tmp
        tmp="$(mktemp -d "${SOURCES}/.tmp.XXXXXX")"
        curl -fsSL -o "${tmp}/.archive.zip" https://github.com/mozilla/pdf.js/releases/download/v6.5.438/pdfjs-6.5.438-dist.zip
        echo "fcbe9ba21d9911843e3502adc178a7f549a524a4055f887bedc942e5490c6ba1  ${tmp}/.archive.zip" | sha256sum -c --quiet
        unzip -q "${tmp}/.archive.zip" -d "${tmp}"
        patch -d "${tmp}" -p1 --no-backup-if-mismatch < "${DIST}/mk/ladybird/patches/pdfjs-6.5.438.patch"
        touch "${tmp}/.purec-ready"
        mv -T "${tmp}" "${dir}"
    fi
    mkdir -p "${out}/build" "${out}/web/locale"
    cp "${dir}"/build/*.mjs "${out}/build/"
    cp -r "${dir}"/web/{viewer.html,viewer.mjs,viewer.css,images,wasm} "${out}/web/"
    cp -r "${dir}/web/locale/en-US" "${out}/web/locale/"
    printf '{"en-us":"en-US/viewer.ftl"}' > "${out}/web/locale/locale.json"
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
    install -m 755 "${build}"/lib{skia,skshaper,skparagraph,skunicode_core,skunicode_icu,bentleyottmann}.so "${lib}/"
    rm -rf "${inc:?}/skia"
    mkdir -p "${inc}/skia"
    (cd "${SOURCES}/skia-148" && find include modules src -name '*.h' -exec cp --parents -t "${inc}/skia" {} +)
    cp -r "${inc}/skia/include/." "${inc}/skia/"
    install -D -m 644 "${DIST}/mk/ladybird/skia-config.cmake" "${STAGE}/usr/share/unofficial-skia/unofficial-skia-config.cmake"
}

# Общие библиотеки Qt для Ladybird. Статическую сборку делает mk/qt/configure.sh, исходники одни.
build_qt() {
    sh "${DIST}/mk/qt/fetch.sh"
    QT_SRC_DIR="${DIST}/qt-src" sh "${DIST}/mk/qt/patch.sh"
    PORT_SUBDIR="${DIST}/qt-src/qtbase" cmake_port qtbase-6.12.0 -DBUILD_SHARED_LIBS=ON \
        -DQT_HOST_PATH="${QT_HOST_PATH:-/usr}" -DQT_HOST_PATH_CMAKE_DIR="${QT_HOST_PATH_CMAKE_DIR:-/usr/lib/cmake}" \
        -DINSTALL_PLUGINSDIR=lib/qt6/plugins -DINSTALL_ARCHDATADIR=lib/qt6 -DINSTALL_DATADIR=share/qt6 -DINSTALL_INCLUDEDIR=include/qt6 \
        -DQT_BUILD_EXAMPLES=OFF -DQT_BUILD_TESTS=OFF -DQT_GENERATE_SBOM=OFF -DQT_QPA_PLATFORMS="minimal;offscreen;purec" -DQT_QPA_DEFAULT_PLATFORM=purec \
        -DFEATURE_gui=ON -DFEATURE_widgets=ON -DFEATURE_accessibility=ON -DFEATURE_library=ON -DFEATURE_process=ON -DFEATURE_icu=ON \
        -DFEATURE_system_zlib=ON -DFEATURE_system_freetype=ON -DFEATURE_system_harfbuzz=ON -DFEATURE_system_png=ON \
        -DFEATURE_system_jpeg=ON -DFEATURE_fontconfig=ON -DFEATURE_system_pcre2=OFF -DFEATURE_system_doubleconversion=OFF \
        -DFEATURE_network=OFF -DFEATURE_sql=OFF -DFEATURE_xml=OFF -DFEATURE_testlib=OFF -DFEATURE_dbus=OFF -DFEATURE_glib=OFF \
        -DFEATURE_opengl=OFF -DINPUT_opengl=no -DFEATURE_vulkan=OFF -DFEATURE_xcb=OFF -DFEATURE_xkbcommon=OFF -DFEATURE_eglfs=OFF \
        -DFEATURE_linuxfb=OFF -DFEATURE_vnc=OFF -DFEATURE_evdev=OFF -DFEATURE_libinput=OFF -DFEATURE_tslib=OFF -DFEATURE_kms=OFF \
        -DFEATURE_printsupport=OFF -DFEATURE_sessionmanager=OFF -DFEATURE_cups=OFF -DFEATURE_storageinfo=OFF -DFEATURE_zstd=OFF \
        -DFEATURE_intelcet=OFF -DFEATURE_stack_protector=OFF -DFEATURE_trivial_auto_var_init_pattern=OFF \
        -DFEATURE_libcpp_hardening=OFF -DFEATURE_relro_now_linker=OFF -DFEATURE_reduce_relocations=OFF
}

for port in "${@:-${ALL[@]}}"; do
    echo "== ${port}"
    "build_${port}"
done

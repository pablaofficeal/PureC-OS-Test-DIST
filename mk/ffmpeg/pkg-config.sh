#!/bin/sh
# pkg-config, который видит только наш sdl2-stage и не подсовывает библиотеки хоста.
bin=${PUREC_BIN_DIR:?}
export PKG_CONFIG_SYSROOT_DIR=$bin/sdl2-stage
export PKG_CONFIG_LIBDIR=$bin/sdl2-stage/usr/lib/pkgconfig
exec pkg-config "$@"

# FFmpeg под PureC OS: динамические ffmpeg, ffprobe и ffplay плюс libav*.so.
# make -C mk/ffmpeg          скачать, настроить, собрать, разложить в bin/ffmpeg-stage
ROOT_DIR ?= $(abspath ../..)
include $(ROOT_DIR)/mk/toolchain.mk

FFMPEG_SRC := $(ROOT_DIR)/ffmpeg
BUILD := $(BIN_DIR)/ffmpeg-build
STAGE := $(BIN_DIR)/ffmpeg-stage
ZLIB_STAGE := $(BIN_DIR)/zlib-stage/usr
SDL_STAGE := $(BIN_DIR)/sdl2-stage/usr
export PUREC_BIN_DIR := $(BIN_DIR)

.PHONY: all configure clean deps
all: $(BUILD)/ffbuild/config.mak
	$(MAKE) -C $(BUILD)
	rm -rf $(STAGE)
	$(MAKE) -C $(BUILD) install DESTDIR=$(STAGE)

deps:
	$(MAKE) -C $(ROOT_DIR)/mk/zlib
	$(MAKE) -C $(ROOT_DIR)/src/libsdl2 -f shared.mk

$(FFMPEG_SRC)/configure:
	$(ROOT_DIR)/mk/ffmpeg/fetch.sh

configure $(BUILD)/ffbuild/config.mak: $(FFMPEG_SRC)/configure Makefile | deps
	@mkdir -p $(BUILD)
	cd $(BUILD) && $(FFMPEG_SRC)/configure --prefix=/usr --libdir=/usr/lib --shlibdir=/usr/lib \
		--enable-cross-compile --arch=x86_64 --target-os=none \
		--cc=$(ROOT_DIR)/mk/cross/x86_64-purec-dcc --ld=$(ROOT_DIR)/mk/cross/x86_64-purec-dcc \
		--pkg-config=$(ROOT_DIR)/mk/ffmpeg/pkg-config.sh --host-cc=cc --ar=llvm-ar --ranlib=llvm-ranlib --nm=llvm-nm --strip=llvm-strip \
		--x86asmexe=$(NASM) --enable-shared --disable-static --enable-pic \
		--enable-pthreads --disable-autodetect --enable-zlib --enable-sdl2 --disable-doc --disable-debug --enable-gpl \
		--extra-cflags=-I$(ZLIB_STAGE)/include --extra-ldflags=-L$(ZLIB_STAGE)/lib

clean:
	rm -rf $(BUILD) $(STAGE)

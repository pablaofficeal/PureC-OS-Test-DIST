# FFmpeg под PureC OS: динамические ffmpeg и ffprobe плюс libav*.so.
# make -C mk/ffmpeg          скачать, настроить, собрать, разложить в bin/ffmpeg-stage
ROOT_DIR ?= $(abspath ../..)
include $(ROOT_DIR)/mk/toolchain.mk

FFMPEG_SRC := $(ROOT_DIR)/ffmpeg
BUILD := $(BIN_DIR)/ffmpeg-build
STAGE := $(BIN_DIR)/ffmpeg-stage
export PUREC_BIN_DIR := $(BIN_DIR)

.PHONY: all configure clean
all: $(BUILD)/ffbuild/config.mak
	$(MAKE) -C $(BUILD)
	rm -rf $(STAGE)
	$(MAKE) -C $(BUILD) install DESTDIR=$(STAGE)

$(FFMPEG_SRC)/configure:
	$(ROOT_DIR)/mk/ffmpeg/fetch.sh

configure $(BUILD)/ffbuild/config.mak: $(FFMPEG_SRC)/configure Makefile
	@mkdir -p $(BUILD)
	cd $(BUILD) && $(FFMPEG_SRC)/configure --prefix=/usr --libdir=/usr/lib --shlibdir=/usr/lib \
		--enable-cross-compile --arch=x86_64 --target-os=none \
		--cc=$(ROOT_DIR)/mk/cross/x86_64-purec-dcc --ld=$(ROOT_DIR)/mk/cross/x86_64-purec-dcc \
		--host-cc=cc --ar=llvm-ar --ranlib=llvm-ranlib --nm=llvm-nm --strip=llvm-strip \
		--x86asmexe=$(NASM) --enable-shared --disable-static --enable-pic \
		--enable-pthreads --disable-autodetect --disable-doc --disable-debug --enable-gpl

clean:
	rm -rf $(BUILD) $(STAGE)

ROOT_DIR ?= $(abspath ../..)
include $(ROOT_DIR)/mk/toolchain.mk

LIBFFI_SRC := $(ROOT_DIR)/libffi
BUILD := $(BIN_DIR)/libffi-build
STAGE := $(BIN_DIR)/wayland-stage
PURE_CC := $(ROOT_DIR)/mk/cross/x86_64-purec-gcc
export PUREC_BIN_DIR := $(BIN_DIR)

.PHONY: all clean

all: $(STAGE)/usr/lib/libffi.a

$(BUILD)/Makefile: $(LIBFFI_SRC)/configure
	@mkdir -p $(BUILD)
	cd $(BUILD) && CC=$(PURE_CC) AR=$(AR) RANLIB=$(CROSS)ranlib CFLAGS="-O2 -fPIC" \
		$(LIBFFI_SRC)/configure --build=x86_64-pc-linux-gnu --host=x86_64-pc-elf \
		--prefix=/usr --disable-shared --enable-static --disable-docs \
		--disable-exec-static-tramp --disable-multi-os-directory

$(STAGE)/usr/lib/libffi.a: $(BUILD)/Makefile
	$(MAKE) -C $(BUILD)
	$(MAKE) -C $(BUILD) install DESTDIR=$(STAGE)
	rm -f $(STAGE)/usr/lib/libffi.la

clean:
	rm -rf $(BUILD)

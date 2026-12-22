ROOT_DIR ?= $(abspath ../..)
include $(ROOT_DIR)/mk/toolchain.mk

WAYLAND_SRC := $(ROOT_DIR)/wayland
BUILD := $(BIN_DIR)/wayland-build
STAGE := $(BIN_DIR)/wayland-stage
CROSS_FILE := $(BIN_DIR)/wayland-cross.ini
PURE_CC := $(ROOT_DIR)/mk/cross/x86_64-purec-gcc
PROGRAM_DIR := $(BIN_DIR)/programs
LIB_DIR := $(STAGE)/usr/lib
export PUREC_BIN_DIR := $(BIN_DIR)

.PHONY: all clean libffi

all: $(LIB_DIR)/libwayland-server.a $(PROGRAM_DIR)/wayland-selftest

libffi:
	$(MAKE) -C $(ROOT_DIR)/mk/libffi

$(CROSS_FILE): cross.ini.in
	@mkdir -p $(BIN_DIR)
	sed -e 's#@CC@#$(PURE_CC)#' -e 's#@CROSS@#$(CROSS)#' -e 's#@STAGE@#$(STAGE)#g' $< > $@

$(BUILD)/build.ninja: $(CROSS_FILE) $(WAYLAND_SRC)/meson.build | libffi
	rm -rf $(BUILD)
	meson setup $(BUILD) $(WAYLAND_SRC) --cross-file $(CROSS_FILE) --prefix=/usr --libdir=lib \
		--buildtype=release -Ddefault_library=static -Dscanner=false -Dtests=false \
		-Ddocumentation=false -Ddtd_validation=false

$(LIB_DIR)/libwayland-server.a: $(BUILD)/build.ninja $(BIN_DIR)/lib/libpurec.a
	ninja -C $(BUILD)
	DESTDIR=$(STAGE) meson install -C $(BUILD) --quiet
	install -D -m 644 $(WAYLAND_SRC)/protocol/wayland.xml $(STAGE)/usr/share/wayland/wayland.xml

$(PROGRAM_DIR)/wayland-selftest: selftest.c $(LIB_DIR)/libwayland-server.a
	@mkdir -p $(PROGRAM_DIR)
	$(PURE_CC) -O2 -Wall -Wextra -I$(STAGE)/usr/include $< $(LIB_DIR)/libwayland-server.a \
		$(LIB_DIR)/libwayland-client.a $(LIB_DIR)/libffi.a -o $@
	$(CROSS)strip $@

clean:
	rm -rf $(BUILD) $(STAGE) $(CROSS_FILE) $(PROGRAM_DIR)/wayland-selftest
	$(MAKE) -C $(ROOT_DIR)/mk/libffi clean

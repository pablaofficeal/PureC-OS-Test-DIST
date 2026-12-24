ROOT_DIR ?= $(abspath ../..)
include $(ROOT_DIR)/mk/toolchain.mk

OUT := $(BIN_DIR)/altman
TARGET := $(OUT)/altman
LIBPUREC := $(DYN_LIB_DIR)/libpurec.so
CFLAGS := -I$(LIBC_DIR)/include/hosted $(DYN_CFLAGS) -Wall -Wextra $(DEPFLAGS)

.PHONY: all clean
all: $(TARGET)

$(OUT)/altman.o: altman.c
	@mkdir -p $(@D)
	$(CC) $(CFLAGS) -c $< -o $@

$(TARGET): $(OUT)/altman.o $(DYN_CRT0) $(LIBPUREC)
	$(LD) $(DYN_EXE_LDFLAGS) -o $@ $(DYN_CRT0) $(OUT)/altman.o $(DYN_LIBPUREC)

$(DYN_CRT0) $(LIBPUREC):
	$(MAKE) -C $(LIBC_DIR)

clean:
	rm -rf $(OUT)

-include $(OUT)/altman.d

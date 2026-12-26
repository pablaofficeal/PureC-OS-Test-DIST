# libz.so.1 для динамических программ. Исходники общие с NetSurf (mk/netsurf/fetch.sh).
ROOT_DIR ?= $(abspath ../..)
include $(ROOT_DIR)/mk/toolchain.mk

ZLIB_SRC := $(ROOT_DIR)/netsurf-libs/zlib
OBJ_DIR := $(BIN_DIR)/obj/zlib-so
STAGE := $(BIN_DIR)/zlib-stage
OUT := $(STAGE)/usr/lib/libz.so.1
PURE_CC := $(ROOT_DIR)/mk/cross/x86_64-purec-dcc
SOURCES := adler32 compress crc32 deflate gzclose gzlib gzread gzwrite infback inffast inflate inftrees trees uncompr zutil
OBJECTS := $(SOURCES:%=$(OBJ_DIR)/%.o)
export PUREC_BIN_DIR := $(BIN_DIR)

.PHONY: all clean
all: $(OUT)

$(OBJ_DIR)/%.o: $(ZLIB_SRC)/%.c
	@mkdir -p $(@D)
	$(PURE_CC) -O2 -DHAVE_UNISTD_H -DHAVE_STDARG_H -D_LARGEFILE64_SOURCE=0 -c $< -o $@

$(OUT): $(OBJECTS)
	@mkdir -p $(@D) $(STAGE)/usr/include
	$(PURE_CC) -shared -Wl,-soname,libz.so.1 $^ -o $@
	ln -sf libz.so.1 $(@D)/libz.so
	install -m 644 $(ZLIB_SRC)/zlib.h $(ZLIB_SRC)/zconf.h $(STAGE)/usr/include/

clean:
	rm -rf $(OBJ_DIR) $(STAGE)

# Кросс-сборка LLVM (clang + lld + пара llvm-утилит) под PureC OS.
# Хостовый clang + mk/sysroot/toolchain.cmake, результат статический ELF.
# tablegen собирается НАТИВНО обычным хостовым clang без нашего тулчейна.
ROOT_DIR ?= $(abspath ../..)
include $(ROOT_DIR)/mk/toolchain.mk

LLVM_SRC := $(ROOT_DIR)/llvm/llvm
BUILD := $(BIN_DIR)/llvm-build
PROGRAM_DIR := $(BIN_DIR)/programs/llvm
JOBS ?= 12

LIBS_STAMP := $(BIN_DIR)/lib/libpurec.a $(BIN_DIR)/lib/libpurefs.a $(BIN_DIR)/lib/libm.a \
	$(BIN_DIR)/lib/crt0.o $(BIN_DIR)/cxx-stage/lib/libc++.a
TARGETS := clang lld llvm-ar llvm-nm llvm-objdump llvm-ranlib clang-resource-headers

CMAKE_FLAGS := -G Ninja -S $(LLVM_SRC) -B $(BUILD) \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_TOOLCHAIN_FILE=$(ROOT_DIR)/mk/sysroot/toolchain.cmake \
	-DCROSS_TOOLCHAIN_FLAGS_NATIVE="-DCMAKE_C_COMPILER=/usr/bin/clang;-DCMAKE_CXX_COMPILER=/usr/bin/clang++" \
	-DLLVM_ENABLE_PROJECTS="clang;lld" \
	-DLLVM_TARGETS_TO_BUILD="X86;AArch64" \
	-DLLVM_HOST_TRIPLE=x86_64-unknown-elf -DLLVM_DEFAULT_TARGET_TRIPLE=x86_64-unknown-elf \
	-DBUILD_SHARED_LIBS=OFF -DLLVM_BUILD_LLVM_DYLIB=OFF -DLLVM_LINK_LLVM_DYLIB=OFF \
	-DLLVM_ENABLE_PIC=OFF -DLLVM_ENABLE_PLUGINS=OFF -DCLANG_PLUGIN_SUPPORT=OFF \
	-DLLVM_ENABLE_PCH=OFF -DLLVM_ENABLE_THREADS=OFF -DLLVM_PARALLEL_LINK_JOBS=1 \
	-DLLVM_ENABLE_ZLIB=FORCE_ON -DZLIB_INCLUDE_DIR=$(BIN_DIR)/ns-stage/include -DZLIB_LIBRARY=$(BIN_DIR)/ns-stage/lib/libz.a -DLLVM_APPEND_VC_REV=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF \
	-DLLVM_ENABLE_TERMINFO=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_FFI=OFF \
	-DLLVM_ENABLE_LIBPFM=OFF -DLLVM_ENABLE_CURL=OFF -DLLVM_ENABLE_HTTPLIB=OFF \
	-DLLVM_ENABLE_BACKTRACES=OFF -DLLVM_ENABLE_CRASH_OVERRIDES=OFF \
	-DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF \
	-DLLVM_INCLUDE_DOCS=OFF -DLLVM_INCLUDE_UTILS=OFF \
	-DCLANG_INCLUDE_TESTS=OFF -DCLANG_INCLUDE_DOCS=OFF -DLLD_INCLUDE_TESTS=OFF \
	-DCLANG_ENABLE_STATIC_ANALYZER=OFF -DCLANG_ENABLE_ARCMT=OFF -DCLANG_ENABLE_OBJC_REWRITER=OFF \
	-DCLANG_BUILD_TOOLS=OFF -DCLANG_ENABLE_CLANGD=OFF \
	-DLLVM_BUILD_TOOLS=OFF -DLLVM_ENABLE_ASSERTIONS=OFF -DLLVM_ENABLE_WARNINGS=OFF \
	-DCLANG_DEFAULT_LINKER=lld -DCLANG_DEFAULT_CXX_STDLIB=libc++ \
	-DCLANG_CONFIG_FILE_SYSTEM_DIR=/etc/clang

# bit.h без __linux__ лезет в machine/endian.h, у нас только endian.h
export PUREC_EXTRA_CFLAGS := -include endian.h
export PATH := $(ROOT_DIR)/mk/llvm/wrap:$(PATH)

.NOTPARALLEL:
.PHONY: all clean FORCE

all: $(BUILD)/.built
	@mkdir -p $(PROGRAM_DIR)
	cp $(BUILD)/bin/clang $(PROGRAM_DIR)/clang
	cp $(BUILD)/bin/lld $(PROGRAM_DIR)/ld.lld
	cp $(BUILD)/bin/llvm-ar $(PROGRAM_DIR)/llvm-ar
	cp $(BUILD)/bin/llvm-nm $(PROGRAM_DIR)/llvm-nm
	cp $(BUILD)/bin/llvm-objdump $(PROGRAM_DIR)/llvm-objdump
	cp $(BUILD)/bin/llvm-ranlib $(PROGRAM_DIR)/llvm-ranlib
	cd $(PROGRAM_DIR) && for f in clang ld.lld llvm-ar llvm-nm llvm-objdump llvm-ranlib; do $(CROSS)strip --strip-debug $$f; done
	cp $(ROOT_DIR)/mk/llvm/etc/clang/*.cfg $(PROGRAM_DIR)/

$(BUILD)/build.ninja: $(LIBS_STAMP)
	sh $(ROOT_DIR)/mk/llvm/patch.sh
	@mkdir -p $(BUILD)
	cmake $(CMAKE_FLAGS)

$(BUILD)/.built: $(BUILD)/build.ninja FORCE
	$(NICE) ninja -C $(BUILD) -k 0 -j$(JOBS) $(TARGETS)
	@touch $@

FORCE:

clean:
	rm -rf $(BUILD) $(PROGRAM_DIR)

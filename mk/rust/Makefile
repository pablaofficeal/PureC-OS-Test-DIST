# Rust под PureC OS: std кроссом с хоста, таргет x86_64-unknown-purec.
# make -C mk/rust            исходники, патч, std, сверка структур с libc
# make -C mk/rust test       собрать stdtest (запускать в госте)
ROOT_DIR ?= $(abspath ../..)
include $(ROOT_DIR)/mk/toolchain.mk

SYSROOT := $(BIN_DIR)/rust-sysroot
KERNEL := $(if $(PUREC_ROOT),$(PUREC_ROOT),$(abspath $(ROOT_DIR)/..))
HEADERS := $(KERNEL)/programs/PureC-OS-Core-Programs/libc/include/hosted
PROGRAM_DIR := $(BIN_DIR)/programs/rust
export BIN_DIR

.PHONY: all std test
all: std

std:
	$(ROOT_DIR)/mk/rust/fetch.sh
	$(ROOT_DIR)/mk/rust/patch.sh
	$(ROOT_DIR)/mk/cxx/build-unwind-so.sh
	$(ROOT_DIR)/mk/rust/build-std.sh
	python3 $(ROOT_DIR)/mk/rust/check_libc_layout.py $(HEADERS) \
		$(wildcard $(ROOT_DIR)/rust/library/vendor/libc-*) $(SYSROOT)

test: std
	@mkdir -p $(PROGRAM_DIR)
	$(ROOT_DIR)/mk/rust/rustc-purec.sh --edition 2024 -O -C strip=debuginfo \
		-o $(PROGRAM_DIR)/stdtest $(ROOT_DIR)/mk/rust/tests/stdtest.rs
	$(ROOT_DIR)/mk/rust/rustc-purec.sh --edition 2024 -O -C strip=debuginfo -C target-feature=-crt-static \
		-o $(PROGRAM_DIR)/stdtest-dyn $(ROOT_DIR)/mk/rust/tests/stdtest.rs

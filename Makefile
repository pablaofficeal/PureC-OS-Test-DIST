PARENT ?= ..
ISO_NAME ?= purec-test-dist

# Порты, сабмодули и исходники живут тут. Из ядра ($(PARENT)) берём только
# исходники. Всё собранное — ядро, модули, libc, программы, порты — лежит в
# своём bin/ дистра; в дерево ядра (bin/, db/, libxcrypt/build, acpi/build)
# дистр не пишет ничего. mk/toolchain.mk тут — прокладка к настоящему.
override DIST_DIR := $(CURDIR)
PUREC_ROOT := $(abspath $(PARENT))
BIN_DIR := $(DIST_DIR)/bin
CRYPT_BUILD := $(BIN_DIR)/obj/libxcrypt
export PUREC_ROOT BIN_DIR CRYPT_BUILD

# Ядро, libc и консольные программы собираются make'ом ядра, но в наш bin/.
KERNEL_MAKE = $(MAKE) -C $(PUREC_ROOT) BIN_DIR=$(BIN_DIR) CRYPT_BUILD=$(CRYPT_BUILD) \
	ACPI_BUILD=$(BIN_DIR)/obj/acpi BUILD_DB=$(BIN_DIR)/builds.db

CORE := $(PUREC_ROOT)/programs/PureC-OS-Core-Programs
# Core-Programs лежит в ядре: с ROOT_DIR=дистр он видит vim/tcc/curl/wolfssl/pkg.
CORE_MAKE = $(MAKE) -C $(CORE) ROOT_DIR=$(DIST_DIR)

.PHONY: all iso clean distclean kernel libraries programs ports packages \
	sdl2 doomgeneric chocolate-doom gnumake userspace help

all: iso

iso:
	PARENT="$(PARENT)" ISO_NAME="$(ISO_NAME)" sh ./build.sh

kernel:
	$(KERNEL_MAKE) kernel

libraries:
	$(KERNEL_MAKE) libraries
	$(MAKE) -C src/libaudio

programs: libraries
	$(KERNEL_MAKE) programs
	# pkg линкуется с bin/lib/libz.a, а её собирает только mk/netsurf — раньше
	# работало лишь потому, что libz оставалась в bin/ от старых сборок.
	$(MAKE) -C mk/netsurf zlib
	@if test -f programs/purec-os-pkg/Makefile; then $(MAKE) -C programs/purec-os-pkg package; else echo "programs/purec-os-pkg not found: the image will have no pkg"; fi
	$(MAKE) -C mk/netsurf curl

ports: libraries
	$(CORE_MAKE) ports
	$(MAKE) -C $(CORE)/micropython ROOT_DIR=$(DIST_DIR)
	@if test -f git/Makefile; then $(MAKE) -C mk/git; else echo "git/ not found, run mk/git/fetch.sh"; fi
	@if test -f openssl/Configure; then $(MAKE) -C mk/openssl; else echo "openssl/ not found, run mk/openssl/fetch.sh"; fi
	@if test -f libffi/configure && test -f wayland/meson.build; then $(MAKE) -C mk/wayland; else echo "libffi/ or wayland/ not found, run mk/libffi/fetch.sh and mk/wayland/fetch.sh"; fi
	@if test -f nasm/configure; then $(MAKE) -C mk/nasm; else echo "nasm/ not found, run mk/nasm/fetch.sh"; fi
	@if test -f binutils/configure; then $(MAKE) -C mk/binutils; else echo "binutils/ not found, run mk/binutils/fetch.sh"; fi
	@if test -f gcc/configure; then $(MAKE) -C mk/gcc; else echo "gcc/ not found, run mk/gcc/fetch.sh"; fi
	$(MAKE) -C src/make

packages: programs
	$(CORE_MAKE) extra packages

sdl2: libraries
	$(MAKE) -C src/libsdl2

doomgeneric: libraries
	$(MAKE) -C src/doom

chocolate-doom: sdl2
	$(MAKE) -C src/chocolate

gnumake: libraries
	$(MAKE) -C src/make

userspace:
	@command -v cargo >/dev/null || { echo "cargo not found, skipping Rust userspace"; exit 0; }
	$(MAKE) -C userspace ROOT_DIR=$(DIST_DIR)

clean:
	rm -rf staging bin

distclean: clean
	rm -rf out

help:
	@echo ""
	@echo "  make                 Live ISO (out/$(ISO_NAME).iso)"
	@echo "  make kernel          kernel and modules from PARENT ($(PARENT)) into bin/"
	@echo "  make programs        core programs, pkg, curl"
	@echo "  make ports           lua, tcc, vim, curl, micropython, git, openssl, wayland, nasm, binutils, gcc, make"
	@echo "  make packages        core packages into bin/core-repo"
	@echo "  make chocolate-doom  SDL2 + Chocolate Doom"
	@echo "  make doomgeneric     doomgeneric"
	@echo "  make userspace       Rust desktop"
	@echo ""

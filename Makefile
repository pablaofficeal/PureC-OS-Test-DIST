PARENT ?= ..
ISO_NAME ?= purec-test-dist

# Порты, сабмодули и исходники живут тут, ядро, libc и bin/ — в $(PARENT).
# mk/toolchain.mk тут — прокладка, которая берёт настоящий из ядра.
override DIST_DIR := $(CURDIR)
PUREC_ROOT := $(abspath $(PARENT))
# Своего bin/ у дистра нет: всё собранное идёт в bin/ ядра.
BIN_DIR := $(PUREC_ROOT)/bin
export PUREC_ROOT BIN_DIR

CORE := programs/PureC-OS-Core-Programs
# Core-Programs лежит в ядре (тут симлинк): без ROOT_DIR он не увидит
# vim/tcc/curl/wolfssl/pkg, которые теперь в дистре.
CORE_MAKE = $(MAKE) -C $(CORE) ROOT_DIR=$(DIST_DIR)

.PHONY: all iso clean distclean kernel libraries programs ports packages \
	sdl2 doomgeneric chocolate-doom gnumake userspace help

all: iso

iso:
	PARENT="$(PARENT)" ISO_NAME="$(ISO_NAME)" sh ./build.sh

kernel:
	$(MAKE) -C $(PARENT) kernel

libraries:
	$(MAKE) -C $(PARENT) libraries
	$(MAKE) -C src/libaudio

programs: libraries
	$(MAKE) -C $(PARENT) programs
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
	rm -rf staging

distclean: clean
	rm -rf out

help:
	@echo ""
	@echo "  make                 Live ISO (out/$(ISO_NAME).iso)"
	@echo "  make kernel          kernel and modules in PARENT ($(PARENT))"
	@echo "  make programs        core programs, pkg, curl"
	@echo "  make ports           lua, tcc, vim, curl, micropython, git, openssl, nasm, binutils, gcc, make"
	@echo "  make packages        core packages into bin/core-repo"
	@echo "  make chocolate-doom  SDL2 + Chocolate Doom"
	@echo "  make doomgeneric     doomgeneric"
	@echo "  make userspace       Rust desktop"
	@echo ""

# Прокладка для портов дистрибутива.
# Порты, исходники и сабмодули живут тут, в Test-DIST. Из ядра (PUREC_ROOT,
# по умолчанию ..) берём только исходники: настоящий toolchain.mk, libc,
# линкер-скрипты. Всё собранное лежит в СВОЁМ bin/ дистра, в дерево ядра
# дистр не пишет ничего.
# Порт включает $(ROOT_DIR)/mk/toolchain.mk как раньше: мы на время подменяем
# ROOT_DIR на ядро, грузим настоящий toolchain.mk и возвращаем ROOT_DIR на
# дистр, чтобы $(ROOT_DIR)/vim, $(ROOT_DIR)/curl и прочие соседи находились тут.
# override — чтобы не перебил ROOT_DIR из командной строки.
override DIST_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
PUREC_ROOT ?= $(abspath $(DIST_DIR)/..)
# bin/ ставим ДО toolchain.mk ядра: он считает от него пути к crt0.o и libc.
BIN_DIR ?= $(DIST_DIR)/bin
override BIN_DIR := $(abspath $(BIN_DIR))
CRYPT_BUILD ?= $(BIN_DIR)/obj/libxcrypt
override ROOT_DIR := $(PUREC_ROOT)
include $(PUREC_ROOT)/mk/toolchain.mk
override ROOT_DIR := $(DIST_DIR)
# export: вложенные make (Core-Programs из mk/netsurf и т.п.) тоже должны
# видеть дистр и его bin/, а не уходить в корень ядра по своему ../..
export PUREC_ROOT DIST_DIR ROOT_DIR BIN_DIR CRYPT_BUILD

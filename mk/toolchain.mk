# Прокладка для портов дистрибутива.
# Порты, исходники и сабмодули живут тут, в Test-DIST, а компилятор, libc,
# bin/ и всё остальное ядро — в родительском репо (по умолчанию ..).
# Порт включает $(ROOT_DIR)/mk/toolchain.mk как раньше, мы на секунду
# подменяем ROOT_DIR на ядро, грузим настоящий toolchain.mk и возвращаем
# ROOT_DIR на дистр, чтобы $(ROOT_DIR)/vim, $(ROOT_DIR)/curl и прочие
# соседи находились тут. override — чтобы не перебил ROOT_DIR из командной строки.
override DIST_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
PUREC_ROOT ?= $(abspath $(DIST_DIR)/..)
override ROOT_DIR := $(PUREC_ROOT)
include $(PUREC_ROOT)/mk/toolchain.mk
override ROOT_DIR := $(DIST_DIR)
# Всё собранное складываем в bin/ ядра: там же crt0.o и libc. Своего bin/ у дистра нет.
override BIN_DIR := $(PUREC_ROOT)/bin
# export: вложенные make (Core-Programs из mk/netsurf и т.п.) тоже должны
# видеть дистр, а не уходить в корень ядра по своему ../..
export PUREC_ROOT DIST_DIR ROOT_DIR BIN_DIR

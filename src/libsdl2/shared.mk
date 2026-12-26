# libSDL2-2.0.so.0 для динамических программ: make -f shared.mk. Кладёт в bin/sdl2-stage/usr.
include Makefile

STAGE := $(BIN_DIR)/sdl2-stage/usr
SO := $(STAGE)/lib/libSDL2-2.0.so.0
SO_OBJECTS := $(SDL_OBJECTS:$(OBJ_DIR)/%.o=$(OBJ_DIR)/pic/%.o) $(OBJ_DIR)/pic/pureaudio.o
PURE_DCC := $(ROOT_DIR)/mk/cross/x86_64-purec-dcc
export PUREC_BIN_DIR := $(BIN_DIR)

.DEFAULT_GOAL := shared
.PHONY: shared
shared: $(SO)

-include $(SO_OBJECTS:.o=.d)

$(OBJ_DIR)/pic/pureaudio.o: $(ROOT_DIR)/src/libaudio/audio.c
	@mkdir -p $(@D)
	$(PURE_DCC) $(DEPFLAGS) -O2 $(SDL_CFLAGS) -c $< -o $@

$(OBJ_DIR)/pic/%.o: $(SDL_DIR)/%.c
	@mkdir -p $(@D)
	$(PURE_DCC) $(DEPFLAGS) -O2 -w $(SDL_CFLAGS) -c $< -o $@

$(SO): $(SO_OBJECTS) sdl2.pc
	@mkdir -p $(@D)/pkgconfig $(STAGE)/include/SDL2
	$(PURE_DCC) -shared -Wl,-soname,libSDL2-2.0.so.0 -Wl,-z,defs $(SO_OBJECTS) \
		$(BIN_DIR)/libgui/libpg.so.2 $(BIN_DIR)/video-backend/libvb.so.1 -o $@
	ln -sf libSDL2-2.0.so.0 $(@D)/libSDL2.so
	cp $(SDL_DIR)/include/*.h $(STAGE)/include/SDL2/
	cp sdl2.pc $(@D)/pkgconfig/sdl2.pc

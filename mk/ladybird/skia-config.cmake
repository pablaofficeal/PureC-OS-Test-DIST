# Ladybird ищет Skia под именем из vcpkg. Определения те же, с которыми собрана libskia.so.
get_filename_component(_skia_root "${CMAKE_CURRENT_LIST_DIR}/../.." ABSOLUTE)
if(NOT TARGET unofficial::skia::skia)
  add_library(unofficial::skia::skia SHARED IMPORTED)
  set_target_properties(unofficial::skia::skia PROPERTIES
    IMPORTED_LOCATION "${_skia_root}/lib/libskia.so"
    IMPORTED_SONAME libskia.so
    INTERFACE_INCLUDE_DIRECTORIES "${_skia_root}/include/skia"
    INTERFACE_COMPILE_DEFINITIONS "SKIA_DLL;SK_CODEC_DECODES_BMP;SK_CODEC_DECODES_WBMP;SK_R32_SHIFT=16;SK_ENABLE_PRECOMPILE;SK_GANESH;SK_DISABLE_TRACING;SK_GAMMA_APPLY_TO_A8")
endif()
unset(_skia_root)

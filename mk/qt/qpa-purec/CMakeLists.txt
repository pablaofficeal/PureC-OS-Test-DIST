if(BUILD_SHARED_LIBS)
    set(purec_vb "${PUREC_BIN}/video-backend/libvb.so.1")
    set(purec_dist "${PUREC_DIST}")
else()
    set(purec_vb "${PUREC_BIN}/video-backend/libvb.a")
    set(purec_dist "${PUREC_ROOT}")
endif()

qt_internal_add_plugin(QPurecIntegrationPlugin
    OUTPUT_NAME qpurec
    PLUGIN_TYPE platforms
    DEFAULT_IF "purec" IN_LIST QT_QPA_PLATFORMS
    SOURCES
        main.cpp
        qpurecintegration.cpp qpurecintegration.h
        qpurecwindow.cpp qpurecwindow.h
        qpurecbackingstore.cpp qpurecbackingstore.h
    INCLUDE_DIRECTORIES
        ${purec_dist}/video-backend/include
    LIBRARIES
        Qt::Core
        Qt::CorePrivate
        Qt::Gui
        Qt::GuiPrivate
        ${purec_vb}
)

qt_internal_extend_target(QPurecIntegrationPlugin CONDITION QT_FEATURE_freetype
    LIBRARIES
        WrapFreetype::WrapFreetype
)

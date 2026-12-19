embed_files(OUTPUT ${CMAKE_CURRENT_BINARY_DIR}/generated/CaBundle.cpp HEADER CaBundle.h NAMESPACE CaBundle FILES
        pem ${BMS_CA_BUNDLE})
embed_files(OUTPUT ${CMAKE_CURRENT_BINARY_DIR}/generated/EmbeddedAssets.cpp HEADER EmbeddedAssets.h
        NAMESPACE EmbeddedAssets FILES
        iconFont ${PROJECT_SOURCE_DIR}/assets/fonts/lucide.ttf
        themePlain ${PROJECT_SOURCE_DIR}/assets/themes/plain/theme.json
        themeDark ${PROJECT_SOURCE_DIR}/assets/themes/dark/theme.json
        themeLight ${PROJECT_SOURCE_DIR}/assets/themes/light/theme.json
        themeIridiumDark ${PROJECT_SOURCE_DIR}/assets/themes/iridium-dark/theme.json
        themeIridiumLight ${PROJECT_SOURCE_DIR}/assets/themes/iridium-light/theme.json)

file(GLOB BMS_BRIDGE_SOURCES CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/Bridge/*.mm)
add_library(bmusic_bridge STATIC ${BMS_BRIDGE_SOURCES} ${CMAKE_CURRENT_BINARY_DIR}/generated/CaBundle.cpp
        ${CMAKE_CURRENT_BINARY_DIR}/generated/EmbeddedAssets.cpp ${CMAKE_CURRENT_SOURCE_DIR}/Bridge/StbImage.cpp)
set_source_files_properties(${CMAKE_CURRENT_SOURCE_DIR}/Bridge/StbImage.cpp PROPERTIES COMPILE_OPTIONS -w)
target_include_directories(bmusic_bridge PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/Bridge/include
        PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/Bridge ${PROJECT_SOURCE_DIR}/third_party/stb)
target_link_libraries(bmusic_bridge PUBLIC app core)
target_compile_options(bmusic_bridge PRIVATE $<$<COMPILE_LANGUAGE:OBJCXX>:-fobjc-arc> -Wall -Wextra)

set(BMS_KIT_LIBRARIES bmusic_bridge app core ffmpeg miniaudio ${BMS_ZLIB_REAL} libcurl_static)
foreach (library mbedtls mbedx509 mbedcrypto everest p256m)
    if (TARGET ${library})
        list(APPEND BMS_KIT_LIBRARIES ${library})
    endif ()
endforeach ()
set(BMS_KIT_FILES "")
foreach (library IN LISTS BMS_KIT_LIBRARIES)
    list(APPEND BMS_KIT_FILES $<TARGET_FILE:${library}>)
endforeach ()

set(BMS_KIT_DIR ${CMAKE_BINARY_DIR}/kit)
add_custom_command(OUTPUT ${BMS_KIT_DIR}/libBMusicKit.a
        COMMAND ${CMAKE_COMMAND} -E make_directory ${BMS_KIT_DIR}
        COMMAND libtool -static -no_warning_for_no_symbols -o ${BMS_KIT_DIR}/libBMusicKit.a ${BMS_KIT_FILES}
        DEPENDS ${BMS_KIT_LIBRARIES}
        COMMENT "Merging the iOS static libraries into libBMusicKit.a"
        COMMAND_EXPAND_LISTS
        VERBATIM)
add_custom_target(BMusicKit ALL DEPENDS ${BMS_KIT_DIR}/libBMusicKit.a)

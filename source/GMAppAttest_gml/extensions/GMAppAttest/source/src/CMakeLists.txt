set(SRC_DIR ${CMAKE_CURRENT_LIST_DIR})

# =============================================================================
# GameMaker iOS integration (optional)
# =============================================================================
set(EXT_GM_XCODEPROJ_OVERRIDE "/ABS/PATH/TO/GAME.xcodeproj" CACHE STRING "" FORCE)
set(EXT_GM_APP_TARGET_OVERRIDE "" CACHE STRING "" FORCE)

# =============================================================================
# Public headers for Apple XCFramework packaging
# Users should edit these to match their project structure.
# The packager will copy these into a headers folder passed to xcodebuild.
# =============================================================================
set(EXT_PUBLIC_HEADERS_IOS
    "${CMAKE_SOURCE_DIR}/src/ios/${PROJECT_NAME}_ios.h;${CMAKE_SOURCE_DIR}/code_gen/ios/${PROJECT_NAME}Internal_ios.h"
    CACHE STRING "Semicolon-separated list of public headers to embed in the iOS xcframework")

set(EXT_PUBLIC_HEADERS_TVOS
    "${CMAKE_SOURCE_DIR}/src/tvos/${PROJECT_NAME}_tvos.h;${CMAKE_SOURCE_DIR}/code_gen/tvos/${PROJECT_NAME}Internal_tvos.h"
    CACHE STRING "Semicolon-separated list of public headers to embed in the tvOS xcframework")

# =============================================================================
# Sources
#  - macOS: src/native = the entry points (GMAppAttest_native.cpp) + the shared core (aa_core.mm)
#  - iOS:   src/ios = the Objective-C++ entry points; aa_core_ios.mm compiles the same core
#  - no other platform is built: the GML script answers "not supported" there
# =============================================================================
if(APPLE AND CMAKE_OSX_SYSROOT MATCHES "iphone")
  file(GLOB TARGET_SRCS CONFIGURE_DEPENDS "${SRC_DIR}/ios/*.mm")
  set_source_files_properties(${TARGET_SRCS} PROPERTIES COMPILE_FLAGS "-fobjc-arc")
elseif(APPLE)
  file(GLOB TARGET_SRCS CONFIGURE_DEPENDS "${SRC_DIR}/native/*.cpp" "${SRC_DIR}/native/*.mm")
  set_source_files_properties("${SRC_DIR}/native/aa_core.mm" PROPERTIES COMPILE_FLAGS "-fobjc-arc")
else()
  message(FATAL_ERROR "GMAppAttest builds for macOS and iOS only")
endif()

target_sources(${PROJECT_NAME} PRIVATE ${TARGET_SRCS})
target_include_directories(${PROJECT_NAME} PRIVATE "${SRC_DIR}" "${SRC_DIR}/native")

if(APPLE AND CMAKE_OSX_SYSROOT MATCHES "iphone")
  # static library: the game's Xcode project links DeviceCheck (iosSystemFrameworkEntries in the .yy)
elseif(APPLE)
  target_link_libraries(${PROJECT_NAME} PRIVATE "-framework Foundation" "-framework DeviceCheck")
  # no user paths in the binary
  target_compile_options(${PROJECT_NAME} PRIVATE "-ffile-prefix-map=${CMAKE_SOURCE_DIR}=.")
endif()

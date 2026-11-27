cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME} WIN32
  "flutter_window.cpp"
  "desktop_pcm.cpp"
  "main.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

# Add preprocessor definitions for the build version.
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION=\"${FLUTTER_VERSION}\"")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MAJOR=${FLUTTER_VERSION_MAJOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MINOR=${FLUTTER_VERSION_MINOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_PATCH=${FLUTTER_VERSION_PATCH}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_BUILD=${FLUTTER_VERSION_BUILD}")

# Disable Windows macros that collide with C++ standard library functions.
target_compile_definitions(${BINARY_NAME} PRIVATE "NOMINMAX")

# Add dependency libraries and include directories. Add any application-specific
# dependencies here.
target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
target_link_libraries(${BINARY_NAME} PRIVATE app_links_plugin)
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib")
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)

# Load the instrument engine only when the user opens the guitar board.
add_library(humtrack_guitar SHARED guitar_engine.cpp)
target_compile_features(humtrack_guitar PRIVATE cxx_std_17)
target_compile_options(humtrack_guitar PRIVATE /EHsc /utf-8)
target_compile_definitions(humtrack_guitar PRIVATE NOMINMAX)
add_dependencies(${BINARY_NAME} humtrack_guitar)

# ui-012: MP3 export through the encoder that ships with Windows (Media
# Foundation). Loaded only when an MP3 is exported.
add_library(humtrack_mp3 SHARED mp3_encoder.cpp)
target_compile_features(humtrack_mp3 PRIVATE cxx_std_17)
target_compile_options(humtrack_mp3 PRIVATE /EHsc /utf-8)
target_compile_definitions(humtrack_mp3 PRIVATE NOMINMAX UNICODE _UNICODE)
target_link_libraries(humtrack_mp3 PRIVATE mf.lib mfplat.lib mfreadwrite.lib mfuuid.lib ole32.lib)
add_dependencies(${BINARY_NAME} humtrack_mp3)

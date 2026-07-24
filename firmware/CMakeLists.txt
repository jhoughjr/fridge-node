# ==============================================================================
# fridge_node — top-level ESP-IDF project file
# ==============================================================================
# Wiring replicated from swiftlang/swift-embedded-examples' esp32-led-strip-sdk
# (https://github.com/swiftlang/swift-embedded-examples/blob/main/esp32-led-strip-sdk/CMakeLists.txt),
# the canonical reference for compiling Embedded Swift inside an ESP-IDF
# project. See firmware/README.md for the full list of what was copied vs.
# adapted for this project.
# ==============================================================================
cmake_minimum_required(VERSION 3.29)

include($ENV{IDF_PATH}/tools/cmake/project.cmake)
idf_build_set_property(MINIMAL_BUILD ON)
project(fridge_node)

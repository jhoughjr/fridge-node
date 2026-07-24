# ==============================================================================
# fridge_node "main" component — Embedded Swift + ESP-IDF wiring
# ==============================================================================
# This mirrors swift-embedded-examples/esp32-led-strip-sdk's main/CMakeLists.txt
# structurally (idf_component_register() for the C sources, then
# idf_component_register_swift() for the Swift sources), but the sensor/HTTP
# logic here needs real C sources of its own (unlike the LED example, which
# had none — it used `SRCS /dev/null`).
#
# idf_component_register_swift() itself — the thing that actually sets the
# riscv32 target triple, -enable-experimental-feature Embedded, -wmo, etc. —
# comes from the espressif/idf_swift managed component declared in
# idf_component.yml. Its implementation (fetched and inspected while building
# this scaffold) is:
#   https://github.com/espressif/esp-swift/blob/main/idf_swift/CMakeLists.txt
# See firmware/README.md for the exact flags it applies.
# ==============================================================================

# C sources: WiFi station connect, HTTP server, and a small set of Swift
# stdlib Unicode stub symbols (see SwiftStubs.c) that Embedded Swift's String
# implementation needs on this platform whenever String does anything beyond
# the most trivial literal-print.
#
# Design note: WiFi/event-loop and httpd are both callback-heavy ESP-IDF C
# APIs, and bridging their callbacks into Swift closures is fragile (closure
# capture / calling convention pitfalls, and ESP-IDF's C callback signatures
# don't map cleanly onto Swift's). So C owns that plumbing here; Swift owns
# the actual logic (sensor read/parse, history, JSON/HTML serialization) and
# is called into from C via two extern "C" entry points implemented in
# Main.swift: fridge_dashboard_html() and fridge_api_json().
idf_component_register(
    SRCS "wifi_connect.c" "http_server.c" "state_lock.c" "SwiftStubs.c"
    INCLUDE_DIRS "."
    PRIV_INCLUDE_DIRS "."
    REQUIRES nvs_flash esp_wifi esp_netif esp_event esp_http_server driver
    PRIV_REQUIRES idf_swift
)

# Whole-module Embedded Swift build: Main.swift (app entry point + C glue)
# plus every source under the sibling SwiftPM package's Sources/FridgeCore.
# FridgeCore is plain, import-free Swift (Embedded-Swift-compatible by
# construction — see repo root Package.swift / Sources/FridgeCore), so it
# compiles straight into this component's single Swift module: no SwiftPM
# integration, module map, or separate library target needed:
# idf_component_register_swift compiles every listed file as one -wmo unit.
file(GLOB FRIDGE_CORE_SOURCES CONFIGURE_DEPENDS
    ${CMAKE_CURRENT_LIST_DIR}/../../Sources/FridgeCore/*.swift
)
if(NOT FRIDGE_CORE_SOURCES)
    message(FATAL_ERROR
        "fridge_node: no Swift sources found under Sources/FridgeCore "
        "(looked in ${CMAKE_CURRENT_LIST_DIR}/../../Sources/FridgeCore). "
        "This firmware/ tree expects to live inside the fridge-node repo "
        "root, next to the FridgeCore SwiftPM package."
    )
endif()

idf_component_register_swift(
    ${COMPONENT_LIB}
    BRIDGING_HEADER ${CMAKE_CURRENT_LIST_DIR}/BridgingHeader.h
    SRCS Main.swift ${FRIDGE_CORE_SOURCES}
)

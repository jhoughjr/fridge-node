// Stub implementations for Swift stdlib Unicode/grapheme-cluster support
// functions that Embedded Swift's String implementation can reference at
// link time on this platform. Copied verbatim (minus the readLine() hook,
// which this project doesn't use — it isn't reading from stdin anywhere)
// from swift-embedded-examples/esp32-uart-echo/main/SwiftStubs.c:
//   https://github.com/swiftlang/swift-embedded-examples/blob/main/esp32-uart-echo/main/SwiftStubs.c
//
// Why this file exists here but not in esp32-led-strip-sdk: that example's
// Swift code barely touches String (no formatting, no concatenation beyond
// a couple of literals), so link-time dead-code elimination never pulls
// these symbols in. fridge_node's Swift side builds JSON and serves HTML
// strings (Api.json / Dashboard.html) and does real String work, which is
// much more likely to reach these symbols — so they're included proactively
// rather than waiting to hit an undefined-symbol link error on first build.
// If the linker still reports missing `_swift_stdlib_*` symbols beyond
// these, add more following the same pattern (stub returning a harmless
// "no match" / empty result — correctness of Unicode-edge-case handling
// isn't a concern for ASCII JSON/HTML output).

#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>

bool _swift_stdlib_isExtendedPictographic(uint32_t scalar) {
    return false;
}

bool _swift_stdlib_isInCB_Consonant(uint32_t scalar) {
    return false;
}

uint8_t _swift_stdlib_getGraphemeBreakProperty(uint32_t scalar) {
    return 0;
}

uint16_t _swift_stdlib_getNormData(uint32_t scalar) {
    return 0;
}

uint32_t _swift_stdlib_getComposition(uint32_t first, uint32_t second) {
    return 0xFFFFFFFF;  // No composition
}

const uint8_t *_swift_stdlib_nfd_decompositions = NULL;

uint32_t _swift_stdlib_getDecompositionEntry(uint32_t scalar) {
    return 0;
}

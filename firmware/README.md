# fridge_node firmware

ESP-IDF + Embedded Swift firmware for the ESP32-C6 fridge temperature/humidity
node. Reads an SHT4x over I2C on a timer, keeps a rolling history in RAM, and
serves both a dashboard page and a JSON API over WiFi.

> **This scaffold has not been compiled against ESP-IDF.** No ESP-IDF
> install or Embedded Swift nightly toolchain was available on the machine
> that authored it. The CMake wiring was replicated from the actual upstream
> examples (see "What this was built from" below), not invented, but expect
> minor fixes on the first real build — most likely in `main/CMakeLists.txt`'s
> Swift flags or the I2C struct field access in `main/Main.swift`. See
> "Riskiest spots" at the bottom before you start debugging a build failure.

## Architecture

- **C** (`wifi_connect.c`, `http_server.c`) owns anything callback-heavy:
  WiFi station connect (ESP-IDF event loop) and the httpd instance. Bridging
  ESP-IDF's C callback signatures into Swift closures is fragile, so this
  project doesn't do it.
- **Swift** (`Main.swift` + the sibling `Sources/FridgeCore` package) owns
  the logic: SHT4x command/CRC/parsing, history, and JSON/HTML
  serialization. C calls into Swift through two `extern "C"` entry points —
  `fridge_dashboard_html()` and `fridge_api_json()` — declared in
  `BridgingHeader.h` and implemented in `Main.swift`.
- `Main.swift` and every `*.swift` file under `../Sources/FridgeCore` are
  compiled together as **one Embedded Swift module** (whole-module, `-wmo`
  is mandatory for Embedded Swift). `FridgeCore` has no imports, so it needs
  no module map or SwiftPM integration to be pulled in this way — see
  `main/CMakeLists.txt`.

## What this was built from

The build wiring is replicated from two real repos, fetched and read while
authoring this scaffold (not from memory/invention):

- [`swiftlang/swift-embedded-examples`](https://github.com/swiftlang/swift-embedded-examples),
  `esp32-led-strip-sdk/` — top-level `CMakeLists.txt` structure
  (`cmake_minimum_required(3.29)`, `include($ENV{IDF_PATH}/tools/cmake/project.cmake)`,
  `idf_build_set_property(MINIMAL_BUILD ON)`, `project(...)`), and the
  `main/CMakeLists.txt` shape (`idf_component_register()` for C sources, then
  `idf_component_register_swift()` for Swift sources).
- The same repo's `esp32-uart-echo/` example — confirmed that `print()` works
  out of the box (no stdio redirection needed for basic console output), the
  "zero-init a C struct then assign fields imperatively" pattern for structs
  like `uart_config_t` (used here for `i2c_master_bus_config_t` /
  `i2c_device_config_t`), the `ms / (1000 / UInt32(configTICK_RATE_HZ))` tick
  conversion (avoids the `pdMS_TO_TICKS` function-like macro, which doesn't
  reliably import into Swift), and critically **`SwiftStubs.c`** — a set of
  `_swift_stdlib_*` Unicode/grapheme stub symbols that Embedded Swift's
  `String` implementation can need at link time. `esp32-led-strip-sdk`
  doesn't ship this file because its Swift code barely touches `String`;
  `esp32-uart-echo` does, and so does this project (JSON/HTML building), so
  `main/SwiftStubs.c` here is copied from that example (minus the
  `readLine()`-specific stub, which this project doesn't need).
- [`espressif/esp-swift`](https://github.com/espressif/esp-swift),
  `idf_swift/CMakeLists.txt` and `idf_swift/project_include.cmake` — this is
  the **actual** Swift compiler invocation. Both example repos above call a
  custom `idf_component_register_swift()` CMake function that they get from
  this managed ESP-IDF component (`espressif/idf_swift`, declared in
  `main/idf_component.yml`); it isn't inlined in either example's own
  CMakeLists.txt, so it had to be traced back to its source to see the real
  flags. As of `idf_swift` v1.0.1, `idf_component_register_swift()` compiles
  with:
  ```
  -target riscv32-none-none-eabi
  -Xcc -march=<extracted from the ESP-IDF C toolchain> -Xcc -mabi=<...>
  -Xfrontend -function-sections
  -enable-experimental-feature Embedded
  -wmo
  -parse-as-library
  -Osize
  -Xcc -fno-pic -Xcc -fno-pie
  -pch-output-dir <build dir>/pch
  -Xfrontend -enable-single-module-llvm-emission
  -import-bridging-header <BridgingHeader.h>
  ```
  plus a post-build `objcopy --remove-section .swift_modhash` step, and it
  forces the final link to use the C++ linker rather than `swiftc`. None of
  that is hand-written in this scaffold's CMake files — it all comes for
  free from depending on `espressif/idf_swift` in `main/idf_component.yml`,
  exactly like both upstream examples do.

## Prerequisites

1. **ESP-IDF v5.5+** (the `idf_swift` component requires `idf: ">=5.4"`;
   v5.4+ is also where the new `driver/i2c_master.h` API used here is
   stable). Install per Espressif's normal instructions, then in every new
   shell:
   ```sh
   . $HOME/esp/esp-idf/export.sh   # or wherever you installed it
   ```

2. **An Embedded Swift toolchain — a `main` development snapshot, NOT the
   Xcode release toolchain.** Embedded Swift is a fast-moving, nightly-only
   feature; Xcode's bundled `swift` will not have `-enable-experimental-feature
   Embedded` support for this target. Install via
   [swiftly](https://www.swift.org/install/):
   ```sh
   swiftly install main-snapshot
   swiftly use main-snapshot
   ```
   If you have other toolchains installed and need to pin which one ESP-IDF's
   CMake picks up (`project_include.cmake` does
   `find_program(CMAKE_Swift_COMPILER swiftc)`, i.e. whatever `swiftc` is
   first on `PATH`), either `swiftly use` the snapshot in this shell before
   building, or set `TOOLCHAINS` to the snapshot's identifier (visible via
   `swiftly list`) for tools that respect it (e.g. `xcrun --toolchain
   "$TOOLCHAINS" swiftc --version` should print the snapshot version).

## Building

From `firmware/`:

```sh
idf.py set-target esp32c6
idf.py menuconfig     # → "Fridge Node" menu: set FRIDGE_WIFI_SSID /
                       #   FRIDGE_WIFI_PASSWORD, and FRIDGE_I2C_SDA/SCL,
                       #   FRIDGE_SAMPLE_INTERVAL_S if you're not using the
                       #   defaults below.
idf.py build flash monitor
```

`idf.py set-target esp32c6` is required even though `sdkconfig.defaults`
already pins `CONFIG_IDF_TARGET="esp32c6"` — that default only takes effect
the first time a build directory is configured; `set-target` is what
actually generates/reconfigures it.

## Wiring (SHT41, default pins)

| SHT41 pin | ESP32-C6 pin              |
| --------- | -------------------------- |
| VCC       | 3V3                         |
| GND       | GND                         |
| SDA       | GPIO6 (`FRIDGE_I2C_SDA`)    |
| SCL       | GPIO7 (`FRIDGE_I2C_SCL`)    |

Both pins are configurable via `idf.py menuconfig` → "Fridge Node" without
touching code. I2C bus speed is fixed at 100 kHz in `Main.swift`.

## Riskiest spots for the first real build

Roughly in order of how likely each one is to actually bite:

1. **`i2c_master_bus_config_t` / `i2c_device_config_t` struct field access.**
   Both contain an anonymous bitfield sub-struct (`flags`) whose exact
   Swift-importer shape (does it get a usable memberwise initializer with
   named bitfield args, the way `led_strip_config_t.flags` did in the
   upstream LED example? Does the outer struct's `T()` zero-init
   initializer exist and work the way it did for `uart_config_t`?) is not
   verified against a real toolchain. `Main.swift` uses the safer
   zero-init-then-assign pattern, but field names/types (`i2c_port`,
   `sda_io_num`, `dev_addr_length`, etc.) were written from ESP-IDF v5.x
   header knowledge, not confirmed against the actual generated Swift
   interface.
2. **`size_t` parameters.** ESP-IDF C APIs like `i2c_master_transmit`/
   `i2c_master_receive` take `size_t` buffer-length parameters. There's no
   Darwin/Glibc-style overlay in this freestanding build to bridge `size_t`
   to Swift `Int`; based on `esp32-uart-echo/main/Uart.swift`'s explicit
   `UInt32(maxLength)` cast when calling `uart_read_bytes`, `size_t` almost
   certainly imports as `UInt32` here, not `Int` — `Main.swift` casts
   accordingly (`UInt32(buf.count)`), but this is inferred from that one
   data point, not confirmed independently.
3. **`CONFIG_FRIDGE_WIFI_SSID` / `_PASSWORD` macro import shape.** Kconfig
   `string` options become `#define CONFIG_FOO "value"` in `sdkconfig.h`.
   Whether the Swift importer turns that into something directly passable
   to a `const char*` parameter (most likely, and what `Main.swift`
   assumes) or into a Swift `String` needing `withCString` first isn't
   confirmed. If the compiler rejects the direct pass, the fix is a
   one-line wrap.
4. **`SwiftStubs.c` symbol set may be incomplete.** It's copied from
   `esp32-uart-echo`'s known-working set, but that example's String usage
   (`print`, `readLine`, path/character manipulation) doesn't necessarily
   exercise the exact same `String` code paths this project's JSON/HTML
   building does. If the linker reports additional missing
   `_swift_stdlib_*` symbols, add more stubs following the same
   harmless-default-return pattern.
5. **`gpio_num_t(rawValue:)` non-failable assumption.** Plain (non-`NS_ENUM`)
   C enums typically import as Swift structs with a non-failable
   `init(rawValue:)`, which is what `Main.swift` assumes for
   `CONFIG_FRIDGE_I2C_SDA`/`_SCL` → `gpio_num_t`. If it's actually a
   failable initializer instead, that's a one-line `!` or `guard let` fix.
6. **`i2c_master_bus_config_t.flags` internal pull-ups default OFF.** Not a
   build risk, a *runtime* one: if your SHT41 breakout doesn't carry its own
   I2C pull-up resistors and the bare ESP32-C6 board doesn't either, reads
   will fail with no obvious compile-time signal. Add external ~4.7k
   pull-ups on SDA/SCL if `fridge_wifi_connect` succeeds but every sample
   logs "SHT4x write failure".
7. **`CONFIG_ESP_MAIN_TASK_STACK_SIZE=8192`** in `sdkconfig.defaults` is a
   guess, not a measurement — `app_main` does WiFi connect, I2C setup, httpd
   start, and the sample loop (with Swift JSON string building) all on one
   task/stack. If you see a stack-overflow panic, raise this further.
8. **WiFi auth mode.** `wifi_connect.c` hardcodes
   `WIFI_AUTH_WPA2_PSK` as the connection threshold. If your AP is WPA3-only
   or mixed-mode and rejects the association, bump it to
   `WIFI_AUTH_WPA2_WPA3_PSK`.

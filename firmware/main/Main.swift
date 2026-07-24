//===----------------------------------------------------------------------===//
// fridge_node — Main.swift
//
// Entry point for the fridge temperature/humidity node. WiFi connect and the
// HTTP server are owned by C (wifi_connect.c / http_server.c) — ESP-IDF's
// event-loop and httpd APIs are callback-heavy in a way that's fragile to
// bridge into Swift closures, so C does that plumbing and Swift does the
// actual logic: SHT4x polling (via FridgeCore.SHT4x), history tracking (via
// FridgeCore.History), and serializing the two HTTP responses (via
// FridgeCore.Api / FridgeCore.Dashboard), exposed to http_server.c through
// two extern "C" entry points below.
//
// Concurrency: `current` / `history` are written by the forever loop in
// app_main (running on ESP-IDF's main task) and read by fridge_api_json(),
// which runs on an ESP-IDF httpd worker task. Both sides go through the
// FreeRTOS mutex behind fridge_state_lock()/fridge_state_unlock()
// (state_lock.c) — a mutex rather than a portMUX critical section because
// History.append can heap-allocate while the lock is held (array growth,
// copy-on-write after a reader snapshot), which is unsafe with interrupts
// masked. `nonisolated(unsafe)` opts these globals out of Swift's own
// actor-isolation checking, since that checking doesn't know about the C
// lock guarding them; correctness is enforced by hand at every access site
// instead (lock, touch, unlock — nothing else runs between).
//===----------------------------------------------------------------------===//

private nonisolated(unsafe) var current: Measurement? = nil
private nonisolated(unsafe) var history = History(capacity: 288)

// fridge_dashboard_html() caches its strdup'd buffer here after the first
// call and returns the same pointer forever after — see that function.
private nonisolated(unsafe) var dashboardHTMLPointer: UnsafePointer<CChar>? = nil

/// Delay in milliseconds, translated to FreeRTOS ticks by hand.
///
/// Deliberately does NOT use the `pdMS_TO_TICKS` macro: it's a function-like
/// macro, and those don't reliably import into Swift. This is the same
/// workaround swift-embedded-examples/esp32-led-strip-sdk's Main.swift uses
/// (`blinkDelayMs / (1000 / UInt32(configTICK_RATE_HZ))`), and esp32-uart-echo's
/// Uart.swift uses the identical expression for its read timeout.
private func delayMs(_ ms: UInt32) {
  vTaskDelay(ms / (1000 / UInt32(configTICK_RATE_HZ)))
}

@_cdecl("app_main")
func main() {
  // 0. Shared-state mutex (see state_lock.h) — must exist before the HTTP
  //    server can call fridge_api_json().
  fridge_state_lock_init()

  // 1. WiFi: blocks until we have an IP, retries forever on failure/drop.
  //    CONFIG_FRIDGE_WIFI_SSID / _PASSWORD are Kconfig string options
  //    (main/Kconfig.projbuild), which reach here as `const char*` object-like
  //    macros via sdkconfig.h (included through BridgingHeader.h) — passed
  //    straight through without any String(cString:) conversion since
  //    fridge_wifi_connect's parameters are themselves `const char*`.
  _ = fridge_wifi_connect(CONFIG_FRIDGE_WIFI_SSID, CONFIG_FRIDGE_WIFI_PASSWORD)

  // 2. I2C bus + SHT4x device, using the new driver/i2c_master.h API
  //    (ESP-IDF v5.2+). Structs are zero-initialized with the C-style `T()`
  //    initializer Swift synthesizes for imported C structs, then fields are
  //    assigned imperatively — the same pattern esp32-uart-echo's Uart.swift
  //    uses for uart_config_t, and the safer bet here given
  //    i2c_master_bus_config_t / i2c_device_config_t contain anonymous
  //    bitfield sub-structs (`flags`) whose exact Swift-importer shape isn't
  //    verified against a real toolchain (see README "Riskiest spots").
  var busConfig = i2c_master_bus_config_t()
  busConfig.i2c_port = -1  // let the driver auto-select a free I2C port
  busConfig.sda_io_num = gpio_num_t(rawValue: CONFIG_FRIDGE_I2C_SDA)
  busConfig.scl_io_num = gpio_num_t(rawValue: CONFIG_FRIDGE_I2C_SCL)
  busConfig.clk_source = I2C_CLK_SRC_DEFAULT
  busConfig.glitch_ignore_cnt = 7
  // `flags` (internal pull-ups, power-down behavior) is left at its
  // zero-init default: internal pull-ups OFF. Most SHT4x breakout boards
  // carry their own pull-ups; wiring straight to a bare ESP32-C6 dev board
  // may need external ~4.7k pull-ups on SDA/SCL, or this flipped on once
  // its real imported field name/shape is confirmed. See README wiring
  // table and "Riskiest spots".

  var busHandle: i2c_master_bus_handle_t? = nil
  guard i2c_new_master_bus(&busConfig, &busHandle) == ESP_OK, let busHandle else {
    fatalError("fridge_node: i2c_new_master_bus failed")
  }

  var devConfig = i2c_device_config_t()
  devConfig.dev_addr_length = I2C_ADDR_BIT_LEN_7
  devConfig.device_address = UInt16(SHT4x.i2cAddress)
  devConfig.scl_speed_hz = 100_000

  var devHandle: i2c_master_dev_handle_t? = nil
  guard i2c_master_bus_add_device(busHandle, &devConfig, &devHandle) == ESP_OK, let devHandle else {
    fatalError("fridge_node: i2c_master_bus_add_device failed")
  }

  // 3. HTTP server — GET / and GET /api.json, see http_server.c.
  _ = fridge_http_start()

  // 4. Sample forever: write the measure command, wait the sensor's
  //    required settling time, read back 6 bytes, parse, publish.
  let intervalMs = UInt32(CONFIG_FRIDGE_SAMPLE_INTERVAL_S) * 1000
  // SHT4x.measurementDelayMicros is in microseconds (10_000 = 10ms); round
  // up to whole milliseconds for delayMs().
  let measurementDelayMs = (SHT4x.measurementDelayMicros + 999) / 1000

  while true {
    let command: [UInt8] = [SHT4x.measureHighPrecision]
    let writeStatus = command.withUnsafeBufferPointer { buf in
      i2c_master_transmit(devHandle, buf.baseAddress, UInt32(buf.count), 1000)
    }

    if writeStatus == ESP_OK {
      delayMs(measurementDelayMs)

      var response = [UInt8](repeating: 0, count: 6)
      let readStatus = response.withUnsafeMutableBufferPointer { buf in
        i2c_master_receive(devHandle, buf.baseAddress, UInt32(buf.count), 1000)
      }

      if readStatus == ESP_OK, let measurement = SHT4x.parse(response) {
        fridge_state_lock()
        current = measurement
        history.append(measurement)
        let sampleCount = history.count
        fridge_state_unlock()

        print("[fridge] sample recorded (history count=\(sampleCount))")
      } else {
        print("[fridge] SHT4x read/CRC failure")
      }
    } else {
      print("[fridge] SHT4x write failure")
    }

    delayMs(intervalMs)
  }
}

/// Called from http_server.c's GET / handler. Returns a pointer to a
/// statically allocated HTML buffer — allocated once (via strdup, on the
/// first request) and cached forever after, never freed.
///
/// Note this does NOT return the pointer produced directly inside a
/// `withCString` closure — that pointer is only guaranteed valid for the
/// duration of the closure, and returning it past that point would be a
/// dangling-pointer bug. `strdup` makes an independent heap copy first,
/// which is safe to keep and hand back on every call.
@_cdecl("fridge_dashboard_html")
func fridge_dashboard_html() -> UnsafePointer<CChar>? {
  if dashboardHTMLPointer == nil {
    dashboardHTMLPointer = Dashboard.html.withCString { UnsafePointer(strdup($0)) }
  }
  return dashboardHTMLPointer
}

/// Called from http_server.c's GET /api.json handler. Returns a freshly
/// heap-allocated (strdup'd) JSON C string on every call; http_server.c
/// sends it and then free()s it.
@_cdecl("fridge_api_json")
func fridge_api_json() -> UnsafeMutablePointer<CChar>? {
  fridge_state_lock()
  let currentSnapshot = current
  let historySnapshot = history
  fridge_state_unlock()

  let json = Api.json(
    current: currentSnapshot,
    history: historySnapshot,
    intervalSeconds: Int(CONFIG_FRIDGE_SAMPLE_INTERVAL_S)
  )
  return json.withCString { strdup($0) }
}

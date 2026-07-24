# fridge-node

A fridge temperature & humidity node for the **ESP32-C6**, written in **Embedded Swift**.

The C6 reads an SHT41 sensor and serves a small dashboard over WiFi. Anything with a
browser is a display — the intended one is a cheap LCD Android phone on a magnet
running a kiosk browser, stuck to the fridge door.

```
┌───────────────┐   I2C    ┌──────────────┐   WiFi/HTTP   ┌────────────────┐
│ SHT41 sensor  ├─────────►│  ESP32-C6    ├──────────────►│ any browser    │
│ (in fridge)   │          │  fridge-node │  /  /api.json │ (kiosk phone)  │
└───────────────┘          └──────────────┘               └────────────────┘
```

## Layout

| Path | What | Builds with |
|---|---|---|
| `Sources/FridgeCore` | Pure-Swift core: SHT4x protocol (CRC, parsing, conversions), history ring buffer, JSON + dashboard rendering. No Foundation, no OS calls — Embedded-Swift-compatible by construction. | Any Swift 6 toolchain |
| `Tests/FridgeCoreTests` | Host-side tests for all of the above (`swift test` on macOS/Linux). | Release toolchain |
| `firmware/` | ESP-IDF project for the ESP32-C6: WiFi station, I2C master, `esp_http_server`, compiled together with `FridgeCore` sources via CMake. | ESP-IDF + Swift nightly ([firmware/README.md](firmware/README.md)) |

The split is deliberate: everything with logic in it runs and is tested on the host;
the firmware layer is thin plumbing (WiFi connect, I2C transactions, HTTP handler
registration) around calls into `FridgeCore`.

## Host development

```sh
swift test
```

That's it — the core library builds with a stock Swift 6 toolchain. (If
`xcode-select -p` points at CommandLineTools, swift-testing won't be found;
run `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test`
instead.) Only the
`firmware/` directory needs the Embedded Swift nightly + ESP-IDF setup.

## Endpoints

- `GET /` — dark-theme dashboard: big °F readout, °C + RH secondary, temperature
  sparkline, staleness indicator. Self-contained (inline CSS/JS), refreshes via fetch
  every 5 s.
- `GET /api.json` — `{"temperature_c":…,"temperature_f":…,"humidity":…,"samples":…,"interval_s":…,"history":[{"c":…,"h":…},…]}`

## Hardware

- **ESP32-C6** devkit (RISC-V — required; Embedded Swift does not target the Xtensa ESP32s)
- **Sensirion SHT41** breakout (I2C addr `0x44`) — temp/RH. The SHT4x heater can also
  burn off condensation, which matters inside a fridge.
- Wiring (defaults, configurable via `idf.py menuconfig` → Fridge Node):

  | SHT41 | ESP32-C6 |
  |---|---|
  | VCC | 3V3 |
  | GND | GND |
  | SDA | GPIO6 |
  | SCL | GPIO7 |

## Fridge deployment notes

- Keep the **C6 outside** the fridge — steel box + condensation are both hostile.
  Run the SHT41 on ~30 cm of ribbon cable through the door gasket; the gasket seals
  around it fine and I2C at 100 kHz doesn't mind the wire.
- Display phone: pick an **LCD** phone (static text 24/7 burns in cheap OLEDs), run
  [Fully Kiosk Browser](https://www.fully-kiosk.com/) pointed at the C6's IP —
  auto-start on boot, screen-on, reconnects after outages. Give the C6 a DHCP
  reservation so the URL never moves.
- The phone lives on a charger; use Fully Kiosk's battery-cycling setting (or a smart
  plug) so the battery isn't held at 100% forever.

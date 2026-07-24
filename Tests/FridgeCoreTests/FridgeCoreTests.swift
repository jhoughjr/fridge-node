import Foundation
import Testing
import FridgeCore

// Foundation also exports a `Measurement`; ours wins in this file.
private typealias Measurement = FridgeCore.Measurement

// MARK: - SHT4x CRC

@Suite struct CRC8Tests {
    @Test func sensirionKnownVector() {
        // From the Sensirion datasheet: CRC of 0xBE 0xEF is 0x92.
        #expect(SHT4x.crc8([0xBE, 0xEF]) == 0x92)
    }

    @Test func emptyInputIsInitValue() {
        #expect(SHT4x.crc8([]) == 0xFF)
    }
}

// MARK: - SHT4x parsing

private func response(rawT: UInt16, rawRH: UInt16) -> [UInt8] {
    let t = [UInt8(rawT >> 8), UInt8(rawT & 0xFF)]
    let rh = [UInt8(rawRH >> 8), UInt8(rawRH & 0xFF)]
    return t + [SHT4x.crc8(t)] + rh + [SHT4x.crc8(rh)]
}

@Suite struct SHT4xParseTests {
    @Test func knownConversion() throws {
        // rawT 0x6666 = 26214 -> -45 + 175 * 0.4 = 25.0 °C
        // rawRH 0x8000 = 32768 -> -6 + 125 * 0.50000763 ≈ 56.5 %
        let m = try #require(SHT4x.parse(response(rawT: 0x6666, rawRH: 0x8000)))
        #expect(abs(m.temperatureC - 25.0) < 0.001)
        #expect(abs(m.relativeHumidity - 56.5) < 0.01)
        #expect(abs(m.temperatureF - 77.0) < 0.001)
    }

    @Test func rejectsWrongLength() {
        #expect(SHT4x.parse([]) == nil)
        #expect(SHT4x.parse([0, 0, 0, 0, 0]) == nil)
        #expect(SHT4x.parse(response(rawT: 0, rawRH: 0) + [0x00]) == nil)
    }

    @Test func rejectsCorruptedCRC() {
        var bad = response(rawT: 0x6666, rawRH: 0x8000)
        bad[2] ^= 0xFF
        #expect(SHT4x.parse(bad) == nil)

        var bad2 = response(rawT: 0x6666, rawRH: 0x8000)
        bad2[5] ^= 0x01
        #expect(SHT4x.parse(bad2) == nil)

        var bad3 = response(rawT: 0x6666, rawRH: 0x8000)
        bad3[0] ^= 0x10 // data corruption caught by CRC
        #expect(SHT4x.parse(bad3) == nil)
    }

    @Test func humidityClampsLow() throws {
        // rawRH 0 -> -6 %, must clamp to 0.
        let m = try #require(SHT4x.parse(response(rawT: 0x6666, rawRH: 0x0000)))
        #expect(m.relativeHumidity == 0)
    }

    @Test func humidityClampsHigh() throws {
        // rawRH 0xFFFF -> 119 %, must clamp to 100.
        let m = try #require(SHT4x.parse(response(rawT: 0x6666, rawRH: 0xFFFF)))
        #expect(m.relativeHumidity == 100)
    }
}

// MARK: - History ring buffer

@Suite struct HistoryTests {
    private func m(_ t: Double) -> Measurement {
        Measurement(temperatureC: t, relativeHumidity: 50)
    }

    @Test func fillsToCapacityInOrder() {
        var h = History(capacity: 3)
        #expect(h.count == 0)
        h.append(m(1)); h.append(m(2))
        #expect(h.count == 2)
        #expect(h.values.map(\.temperatureC) == [1, 2])
    }

    @Test func wrapsOldestFirst() {
        var h = History(capacity: 3)
        for t in 1...5 { h.append(m(Double(t))) }
        #expect(h.count == 3)
        #expect(h.capacity == 3)
        #expect(h.values.map(\.temperatureC) == [3, 4, 5])
    }

    @Test func zeroCapacityIsInert() {
        var h = History(capacity: 0)
        h.append(m(1))
        #expect(h.count == 0)
        #expect(h.values.isEmpty)
    }
}

// MARK: - FixedFormat

@Suite struct FixedFormatTests {
    @Test(arguments: [
        (25.04, "25.0"),
        (25.96, "26.0"),
        (-3.96, "-4.0"),
        (-0.04, "0.0"),   // never "-0.0"
        (0.0, "0.0"),
        (100.0, "100.0"),
        (-45.0, "-45.0"),
        (0.05, "0.1"),
        (-0.05, "-0.1"),
        (56.5009, "56.5"),
    ])
    func formats(_ value: Double, _ expected: String) {
        #expect(FixedFormat.oneDecimal(value) == expected)
    }
}

// MARK: - Api JSON

@Suite struct ApiTests {
    private func decode(_ s: String) throws -> [String: Any] {
        let obj = try JSONSerialization.jsonObject(with: Data(s.utf8))
        return try #require(obj as? [String: Any])
    }

    @Test func populated() throws {
        var h = History(capacity: 4)
        h.append(Measurement(temperatureC: 3.0, relativeHumidity: 40.0))
        h.append(Measurement(temperatureC: 3.5, relativeHumidity: 41.2))
        let current = Measurement(temperatureC: 3.5, relativeHumidity: 41.2)

        let json = try decode(Api.json(current: current, history: h, intervalSeconds: 30))

        #expect(json["temperature_c"] as? Double == 3.5)
        #expect(json["temperature_f"] as? Double == 38.3)
        #expect(json["humidity"] as? Double == 41.2)
        #expect(json["samples"] as? Int == 2)
        #expect(json["interval_s"] as? Int == 30)

        let history = try #require(json["history"] as? [[String: Any]])
        #expect(history.count == 2)
        #expect(history[0]["c"] as? Double == 3.0)
        #expect(history[0]["h"] as? Double == 40.0)
        #expect(history[1]["c"] as? Double == 3.5)
    }

    @Test func nilCurrentIsValidJSONWithNulls() throws {
        let json = try decode(Api.json(current: nil, history: History(capacity: 4), intervalSeconds: 60))
        #expect(json["temperature_c"] is NSNull)
        #expect(json["temperature_f"] is NSNull)
        #expect(json["humidity"] is NSNull)
        #expect(json["samples"] as? Int == 0)
        let history = try #require(json["history"] as? [Any])
        #expect(history.isEmpty)
    }
}

// MARK: - Dashboard

@Suite struct DashboardTests {
    @Test func pollsTheApi() {
        #expect(Dashboard.html.contains("fetch("))
        #expect(Dashboard.html.contains("/api.json"))
    }

    @Test func isSelfContained() {
        // No external resources — the C6 is the only server around.
        #expect(!Dashboard.html.contains("http://"))
        #expect(!Dashboard.html.contains("https://"))
        #expect(!Dashboard.html.contains("src=\"//"))
    }
}

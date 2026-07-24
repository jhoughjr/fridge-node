/// Sensirion SHT4x temperature/humidity sensor: I2C constants, CRC-8, and
/// raw-response parsing.
public enum SHT4x {
    public static let i2cAddress: UInt8 = 0x44
    public static let measureHighPrecision: UInt8 = 0xFD
    public static let softReset: UInt8 = 0x94
    public static let measurementDelayMicros: UInt32 = 10_000

    /// CRC-8 with polynomial 0x31, initial value 0xFF, no input/output
    /// reflection, no final XOR (Sensirion SHT4x checksum algorithm).
    public static func crc8<S: Sequence>(_ bytes: S) -> UInt8 where S.Element == UInt8 {
        var crc: UInt8 = 0xFF
        for byte in bytes {
            crc ^= byte
            var bitIndex = 0
            while bitIndex < 8 {
                if crc & 0x80 != 0 {
                    crc = (crc << 1) ^ 0x31
                } else {
                    crc = crc << 1
                }
                bitIndex += 1
            }
        }
        return crc
    }

    /// Parses a 6-byte SHT4x measurement response
    /// (T_msb, T_lsb, T_crc, RH_msb, RH_lsb, RH_crc).
    /// Returns nil if the length is wrong or either CRC fails.
    public static func parse(_ response: [UInt8]) -> Measurement? {
        guard response.count == 6 else { return nil }

        let tMsb = response[0]
        let tLsb = response[1]
        let tCrc = response[2]
        let rhMsb = response[3]
        let rhLsb = response[4]
        let rhCrc = response[5]

        guard crc8([tMsb, tLsb]) == tCrc else { return nil }
        guard crc8([rhMsb, rhLsb]) == rhCrc else { return nil }

        let rawT = (UInt16(tMsb) << 8) | UInt16(tLsb)
        let rawRH = (UInt16(rhMsb) << 8) | UInt16(rhLsb)

        let temperatureC = -45.0 + 175.0 * Double(rawT) / 65535.0
        let relativeHumidity = -6.0 + 125.0 * Double(rawRH) / 65535.0

        return Measurement(temperatureC: temperatureC, relativeHumidity: relativeHumidity)
    }
}

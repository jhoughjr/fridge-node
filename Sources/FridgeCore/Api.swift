/// JSON rendering for the sensor node's HTTP API.
public enum Api {
    /// Renders:
    /// {"temperature_c":X,"temperature_f":X,"humidity":X,"samples":N,"interval_s":I,"history":[{"c":X,"h":X},...]}
    ///
    /// All doubles are rendered via FixedFormat.oneDecimal. When `current`
    /// is nil, "temperature_c"/"temperature_f"/"humidity" are JSON null
    /// (still valid JSON).
    public static func json(current: Measurement?, history: History, intervalSeconds: Int) -> String {
        var result = "{"

        result += "\"temperature_c\":"
        result += current.map { FixedFormat.oneDecimal($0.temperatureC) } ?? "null"

        result += ",\"temperature_f\":"
        result += current.map { FixedFormat.oneDecimal($0.temperatureF) } ?? "null"

        result += ",\"humidity\":"
        result += current.map { FixedFormat.oneDecimal($0.relativeHumidity) } ?? "null"

        result += ",\"samples\":"
        result += String(history.count)

        result += ",\"interval_s\":"
        result += String(intervalSeconds)

        result += ",\"history\":["
        let values = history.values
        var index = 0
        while index < values.count {
            if index > 0 {
                result += ","
            }
            let m = values[index]
            result += "{\"c\":"
            result += FixedFormat.oneDecimal(m.temperatureC)
            result += ",\"h\":"
            result += FixedFormat.oneDecimal(m.relativeHumidity)
            result += "}"
            index += 1
        }
        result += "]}"

        return result
    }
}

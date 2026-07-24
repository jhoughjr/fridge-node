/// Integer-math number formatting. Double string interpolation
/// ("\(someDouble)") is unavailable in Embedded Swift, so anything that
/// needs to render a Double as text goes through here instead.
public enum FixedFormat {
    /// Formats with exactly 1 decimal place using integer math and
    /// round-half-away-from-zero, e.g. 25.04 -> "25.0", -3.96 -> "-4.0",
    /// -0.04 -> "0.0" (never "-0.0").
    public static func oneDecimal(_ value: Double) -> String {
        let scaled = value * 10.0
        let roundedScaled: Int64 = scaled >= 0 ? Int64(scaled + 0.5) : Int64(scaled - 0.5)

        let isNegative = roundedScaled < 0
        let magnitude = isNegative ? -roundedScaled : roundedScaled
        let whole = magnitude / 10
        let frac = magnitude % 10

        var result = isNegative ? "-" : ""
        result += String(whole)
        result += "."
        result += String(frac)
        return result
    }
}

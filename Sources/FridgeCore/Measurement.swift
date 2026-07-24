/// A single temperature/humidity reading.
public struct Measurement {
    public let temperatureC: Double
    /// Relative humidity as a percentage, clamped to 0...100.
    public let relativeHumidity: Double

    public init(temperatureC: Double, relativeHumidity: Double) {
        self.temperatureC = temperatureC
        var clamped = relativeHumidity
        if clamped < 0 {
            clamped = 0
        } else if clamped > 100 {
            clamped = 100
        }
        self.relativeHumidity = clamped
    }

    public var temperatureF: Double {
        temperatureC * 9.0 / 5.0 + 32.0
    }
}

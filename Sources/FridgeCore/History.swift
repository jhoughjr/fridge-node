/// A fixed-capacity ring buffer of measurements, oldest to newest.
public struct History {
    private var storage: [Measurement]
    private var start: Int
    private var storedCount: Int
    public let capacity: Int

    public init(capacity: Int) {
        self.capacity = capacity
        self.storage = []
        self.start = 0
        self.storedCount = 0
    }

    public mutating func append(_ m: Measurement) {
        guard capacity > 0 else { return }
        if storage.count < capacity {
            storage.append(m)
            storedCount = storage.count
        } else {
            storage[start] = m
            start = (start + 1) % capacity
        }
    }

    /// Values ordered oldest to newest.
    public var values: [Measurement] {
        guard storedCount == capacity, capacity > 0 else {
            return storage
        }
        var result: [Measurement] = []
        var i = 0
        while i < capacity {
            result.append(storage[(start + i) % capacity])
            i += 1
        }
        return result
    }

    public var count: Int {
        storedCount
    }
}

/// A 0...1 value driven by sliding.
public struct Level {
    public private(set) var value: Double
    private let fullRangeDistance: Double

    public init(_ value: Double, tuning: Tuning = Tuning()) {
        self.value = min(max(value, 0), 1)
        fullRangeDistance = tuning.fullRangeDistance
    }

    /// Moves by a distance in millimetres. Returns true on newly reaching 0 or 1.
    public mutating func slide(by distance: Double) -> Bool {
        let old = value
        value = min(max(old + distance / fullRangeDistance, 0), 1)
        return value != old && (value == 0 || value == 1)
    }
}

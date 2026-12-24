/// A 0...1 value driven by sliding.
public struct Level {
    /// Worth a haptic tick.
    public enum Feedback: Equatable { case step, limit }

    public private(set) var value: Double
    private let fullRangeDistance: Double
    private let hapticStep: Double
    private var lastTick: Double

    public init(_ value: Double, tuning: Tuning = Tuning()) {
        self.value = min(max(value, 0), 1)
        fullRangeDistance = tuning.fullRangeDistance
        hapticStep = tuning.hapticStep
        lastTick = self.value
    }

    /// Moves by a distance in millimetres. Returns `.limit` on newly reaching 0
    /// or 1, and `.step` each `hapticStep` of travel since the last tick.
    public mutating func slide(by distance: Double) -> Feedback? {
        let old = value
        value = min(max(old + distance / fullRangeDistance, 0), 1)
        let hitLimit = value != old && (value == 0 || value == 1)
        // Measured from the last tick, so a trembling finger can't buzz on a boundary.
        guard hitLimit || abs(value - lastTick) >= hapticStep - 1e-9 else { return nil }
        lastTick = value
        return hitLimit ? .limit : .step
    }
}

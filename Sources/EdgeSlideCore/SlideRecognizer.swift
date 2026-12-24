public enum Edge: Equatable { case left, right }

/// A finger on the trackpad, in millimetres from the bottom-left corner.
public struct Contact: Equatable {
    public var id: Int
    public var x: Double
    public var y: Double

    public init(id: Int, x: Double, y: Double) {
        self.id = id
        self.x = x
        self.y = y
    }
}

/// Recognises a one-finger hold at the edge of one trackpad, then a vertical slide.
public struct SlideRecognizer {
    public enum Event: Equatable {
        case began(Edge)
        /// Distance moved since the last event, in millimetres; up is positive.
        case moved(Double)
        case ended
    }

    private enum State {
        case idle
        case pending(edge: Edge, start: Contact, landed: Double)
        case sliding(last: Contact)
        /// Ignores everything until every finger lifts.
        case blocked
    }

    private let width: Double
    private let tuning: Tuning
    private var state = State.idle

    public init(width: Double, tuning: Tuning = Tuning()) {
        self.width = width
        self.tuning = tuning
    }

    /// True from an eligible finger landing at an edge until it lifts or is
    /// ruled out, so the cursor can be held before the slide is certain.
    public var isTracking: Bool {
        switch state {
        case .pending, .sliding: true
        case .idle, .blocked: false
        }
    }

    /// Feeds every finger currently touching the trackpad, at a time in seconds.
    public mutating func update(_ contacts: [Contact], at time: Double) -> Event? {
        guard let finger = contacts.first else { return finish(.idle) }
        guard contacts.count == 1 else { return finish(.blocked) }

        switch state {
        case .idle:
            if let edge = edge(at: finger.x) {
                state = .pending(edge: edge, start: finger, landed: time)
            } else {
                state = .blocked
            }
            return nil

        case .pending(let edge, let start, let landed):
            guard finger.id == start.id else { return finish(.blocked) }
            let dx = abs(finger.x - start.x), dy = abs(finger.y - start.y)
            let distance = (dx * dx + dy * dy).squareRoot()
            if time - landed < tuning.holdDuration {
                return distance > tuning.holdTolerance ? finish(.blocked) : nil
            }
            guard distance >= tuning.activationDistance else { return nil }
            guard dy >= dx * tuning.verticalRatio else { return finish(.blocked) }
            state = .sliding(last: finger)
            return .began(edge)

        case .sliding(let last):
            guard finger.id == last.id else { return finish(.blocked) }
            state = .sliding(last: finger)
            return .moved(finger.y - last.y)

        case .blocked:
            return nil
        }
    }

    /// Abandons the current touch; nothing more happens until all fingers lift.
    public mutating func cancel() {
        state = .blocked
    }

    private mutating func finish(_ next: State) -> Event? {
        defer { state = next }
        if case .sliding = state { return .ended }
        return nil
    }

    private func edge(at x: Double) -> Edge? {
        if x <= tuning.edgeWidth { return .left }
        if x >= width - tuning.edgeWidth { return .right }
        return nil
    }
}

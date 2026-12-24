/// How the gesture feels. All distances are in millimetres on the trackpad.
public struct Tuning {
    /// A slide must begin this close to the left or right edge.
    public var edgeWidth = 8.0
    /// How far the finger moves before the slide is recognised.
    public var activationDistance = 4.0
    /// At recognition, vertical movement must exceed horizontal by this factor.
    public var verticalRatio = 1.5
    /// How far to slide to go from 0% to 100%.
    public var fullRangeDistance = 70.0

    public init() {}
}

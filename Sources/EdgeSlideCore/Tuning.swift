/// How the gesture feels. All distances are in millimetres on the trackpad.
public struct Tuning {
    /// A slide must begin this close to the left or right edge.
    public var edgeWidth = 8.0
    /// How long a finger must rest at the edge before it can start a slide, in seconds.
    public var holdDuration = 0.25
    /// How far a resting finger may wobble. Moving further before `holdDuration`
    /// is up means it was ordinary pointing.
    public var holdTolerance = 2.0
    /// How far the finger moves before the slide is recognised.
    public var activationDistance = 4.0
    /// At recognition, vertical movement must exceed horizontal by this factor.
    public var verticalRatio = 1.5
    /// How far to slide to go from 0% to 100%.
    public var fullRangeDistance = 70.0

    /// How much the level changes between haptic ticks.
    public var hapticStep = 0.05

    public init() {}
}

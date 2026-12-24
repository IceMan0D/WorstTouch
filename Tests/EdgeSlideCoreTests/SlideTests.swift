import Testing
@testable import EdgeSlideCore

private func run(_ frames: [[Contact]], width: Double = 125) -> [SlideRecognizer.Event] {
    var recognizer = SlideRecognizer(width: width)
    return frames.compactMap { recognizer.update($0) }
}

private func at(_ x: Double, _ y: Double, id: Int = 1) -> [Contact] { [Contact(id: id, x: x, y: y)] }

@Test func slidesOnEachEdge() {
    #expect(run([at(3, 20), at(3, 25), at(3, 30), []]) == [.began(.left), .moved(5), .ended])
    #expect(run([at(122, 50), at(122, 45), at(122, 40), []]) == [.began(.right), .moved(-5), .ended])
    #expect(run([at(154, 50), at(154, 55)], width: 156) == [.began(.right)])
    #expect(run([at(122, 50), at(122, 55)], width: 156) == [])
}

@Test func ignoresSmallMovementsAndTaps() {
    #expect(run([at(3, 20), at(3, 23), []]) == [])
}

@Test func ignoresFingerThatDriftsToTheEdge() {
    #expect(run([at(60, 20), at(3, 20), at(3, 40), []]) == [])
}

@Test func ignoresHorizontalAndDiagonalMovement() {
    #expect(run([at(3, 20), at(9, 21), at(9, 50)]) == [])
    #expect(run([at(3, 20), at(7, 24), at(7, 50)]) == [])
}

@Test func keepsGoingWhenDriftingInward() {
    #expect(run([at(3, 20), at(3, 25), at(40, 30)]) == [.began(.left), .moved(5)])
}

@Test func secondFingerEndsUntilAllLift() {
    let two = at(3, 30) + at(60, 30, id: 2)
    #expect(run([at(3, 20), at(3, 25), two, at(3, 40), at(3, 50)]) == [.began(.left), .ended])
    #expect(run([two, at(3, 30), at(3, 50)]) == [])
    #expect(run([two, [], at(3, 20), at(3, 25)]) == [.began(.left)])
}

@Test func cancelWaitsForLift() {
    var recognizer = SlideRecognizer(width: 125)
    _ = recognizer.update(at(3, 20))
    _ = recognizer.update(at(3, 25))
    recognizer.cancel()
    #expect(recognizer.update(at(3, 35)) == nil)
    #expect(recognizer.update([]) == nil)
    #expect(recognizer.update(at(3, 20)) == nil)
    #expect(recognizer.update(at(3, 25)) == .began(.left))
}

@Test func tracksFromLandingUntilRuledOut() {
    var recognizer = SlideRecognizer(width: 125)
    _ = recognizer.update(at(3, 20))
    #expect(recognizer.isTracking)
    _ = recognizer.update(at(9, 20))
    #expect(!recognizer.isTracking)
    _ = recognizer.update([])
    _ = recognizer.update(at(60, 20))
    #expect(!recognizer.isTracking)
}

@Test func levelIsRelativeAndClamped() {
    var level = Level(0.5)
    #expect(level.slide(by: 7) == false)
    #expect(abs(level.value - 0.6) < 1e-9)
    #expect(level.slide(by: 700) == true)
    #expect(level.slide(by: 5) == false)
    // Reversing responds immediately, without unwinding the overshoot.
    #expect(level.slide(by: -7) == false)
    #expect(abs(level.value - 0.9) < 1e-9)
    #expect(level.slide(by: -100) == true)
    #expect(level.value == 0)
}

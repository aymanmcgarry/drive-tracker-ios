import XCTest

/// Five minutes of tapping anywhere, three times. The same number always gives the same taps, so a crash can be repeated.
final class RandomTapTests: XCTestCase {
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state ^ (state >> 29)
        }
    }

    private func tapAround(_ number: UInt64) {
        var dice = Dice(state: number)
        let app = XCUIApplication(), phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launchArguments = ["-demo", "21"]
        app.launch()
        let end = Date.now + 300
        var taps = 0
        while Date.now < end {
            let spot = app.coordinate(withNormalizedOffset: .init(dx: .random(in: 0.03...0.97, using: &dice), dy: .random(in: 0.06...0.94, using: &dice)))
            switch Int.random(in: 0..<10, using: &dice) {
            case 0: spot.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: .random(in: 0.1...0.9, using: &dice))))
            case 1: spot.doubleTap()
            default: spot.tap()
            }
            taps += 1
            XCTAssertNotEqual(app.state, .notRunning, "stopped after \(taps) taps with \(number)")
            if app.state != .runningForeground { app.activate() }
            if taps % 15 == 0, phone.alerts.firstMatch.exists { phone.alerts.buttons.firstMatch.tap() }
        }
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 10), "a screen with nothing to tap")
        app.launch()
        XCTAssertTrue(app.buttons["Start a drive"].waitForExistence(timeout: 20), "opens again afterwards")
    }

    func testFirstFiveMinutes() { tapAround(11) }
    func testSecondFiveMinutes() { tapAround(2027) }
    func testThirdFiveMinutes() { tapAround(90210) }
}

import XCTest
@testable import DriveCore

/// Apple's page for the plan doesn't always come. The second press must lead somewhere.
final class PlanPageTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testTheFirstPressAsksApple() {
        var page = PlanPage()
        XCTAssertFalse(page.press(at: start))
        XCTAssertTrue(page.isOpen)
    }

    func testAPressWhileNothingCameOpensTheBrowser() {
        var page = PlanPage()
        _ = page.press(at: start)
        XCTAssertTrue(page.press(at: start + 300), "still waiting for Apple, however long ago")
        XCTAssertFalse(page.isOpen)
        XCTAssertFalse(page.press(at: start + 301), "then Apple gets another try")
        XCTAssertTrue(page.isOpen)
    }

    func testAPageThatWasGoneAtOnceCountsToo() {
        var page = PlanPage()
        _ = page.press(at: start)
        page.isOpen = false
        XCTAssertTrue(page.press(at: start + 29))
        XCTAssertFalse(page.isOpen)
    }

    func testLaterItIsAFreshStart() {
        var page = PlanPage()
        _ = page.press(at: start)
        page.isOpen = false
        XCTAssertFalse(page.press(at: start + 30))
        XCTAssertTrue(page.isOpen)
    }

    func testAClockThatWasSetBack() {
        var page = PlanPage()
        _ = page.press(at: start)
        page.isOpen = false
        XCTAssertFalse(page.press(at: start - 86_400), "a wrong clock doesn't send people to the browser")
    }
}

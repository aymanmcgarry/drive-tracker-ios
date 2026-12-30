import StoreKitTest
import XCTest

/// Can everyone read it and tap it? Goes through the screens with Apple's own check, and again with the largest letters.
final class CheckupTests: XCTestCase {
    private let app = XCUIApplication()
    private var problems: [String] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
        let store = try SKTestSession(configurationFileNamed: "Roadquilt")
        store.resetToDefaultState()
        store.clearTransactions()
    }

    private enum Letters: String {
        case normal = "UICTContentSizeCategoryL", largest = "UICTContentSizeCategoryAccessibilityXXXL"
    }

    private func open(_ letters: Letters, _ arguments: String...) {
        app.launchArguments = arguments + ["-UIPreferredContentSizeCategoryName", letters.rawValue]
        app.launch()
    }

    private func picture(_ name: String) {
        Thread.sleep(forTimeInterval: 2)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "screen-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func check(_ screen: String) throws {
        Thread.sleep(forTimeInterval: 2)
        if #available(iOS 26, *), UIDevice.current.model.hasPrefix("iPad") {
            // Apple's window buttons sit in the top left corner there.
            let corner = [app.buttons["Close"], app.buttons["Back"], app.descendants(matching: .any)["total"]].map(\.firstMatch).filter { $0.exists && $0.isHittable }
            for one in corner where one.frame.minY - app.frame.minY < 40 { problems.append("\(screen): \(one.label) is under the window buttons") }
        }
        let map = app.maps.firstMatch, mapFrame = map.exists ? map.frame : .null
        try app.performAccessibilityAudit { issue in
            let element = issue.element
            // Town and road names belong to Apple's map.
            if element == nil || element!.elementType == .map { return true }
            // Letters stop growing at a size where signs still fit (signLetters). testTheLargestLetters shows that size.
            if issue.compactDescription.contains("partially unsupported") { return true }
            // "Lock Screen button" is what Apple calls the thing this row is about.
            if element!.label == "Add the Lock Screen button" { return true }
            if ["Legal", "Maps", "Apple Maps"].contains(element!.label) { return true }
            // On the smallest iPhone this list goes on under the button, and half a line can't be read before scrolling.
            if screen == "road posters", issue.auditType == .contrast, element!.frame.maxY > self.app.buttons["Share poster"].firstMatch.frame.minY, element!.label != "Share poster" { return true }
            // The same for what a sheet on an iPad only shows after scrolling.
            if issue.auditType == .contrast, !element!.isHittable { return true }
            if mapFrame.contains(element!.frame), element!.elementType == .other { return true }
            self.problems.append("\(screen): \(issue.compactDescription) [\(element!.label)] \(element!.frame)")
            return true
        }
    }

    private func press(_ name: String) {
        XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 15), "no \(name) button")
        Thread.sleep(forTimeInterval: 1) // on a slow Mac the page can still be on its way up, and then the touch goes by
        (app.buttons.matching(identifier: name).allElementsBoundByIndex.last { $0.isHittable } ?? app.buttons[name].firstMatch).tap()
    }

    private func waitFor(_ part: String) {
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
        // A picture of the map comes from Apple's servers, and the app itself gives up after 20 seconds.
        if !found.waitForExistence(timeout: 30) {
            picture("failed-\(part)")
            XCTFail("never saw \(part)")
        }
    }

    func testEveryScreenPassesApplesCheck() throws {
        open(.normal, "-freshStart")
        waitFor("Start a drive")
        try check("first open")
        open(.normal, "-freshStart", "-parked")
        waitFor("Keep going")
        try check("saved for you")
        open(.normal, "-demo", "21")
        waitFor("11 older drives")
        try check("map")
        app.descendants(matching: .any)["card"].firstMatch.tap()
        waitFor("Subscribe for $4.99 a month")
        XCTAssertLessThanOrEqual(app.buttons["Subscribe for $4.99 a month"].frame.maxY, app.frame.maxY, "the whole button shows without scrolling, on the smallest iPhone too")
        if UIDevice.current.model.hasPrefix("iPad") { XCTAssertTrue(app.buttons["Restore"].firstMatch.isHittable, "Restore, Terms and Privacy show without scrolling") }
        picture("checkup-pay")
        try check("pay")
        press("Not now")
        press("Your road sign")
        waitFor("Point Reyes, ")
        try check("road sign")
        press("Close")
        press("Road posters")
        waitFor("Poster of")
        try check("road posters")
        press("Close")
        press("Settings")
        waitFor("Export all drives")
        try check("settings")
        press("Add the Lock Screen button")
        waitFor("Got it")
        try check("lock screen tip")
        press("Got it")
        press("Start with your car")
        waitFor("Got it")
        try check("car tip")
        press("Got it")
        press("Privacy and terms")
        waitFor("There are no ads")
        try check("privacy")
        open(.normal, "-demo", "10")
        waitFor("Mount Tamalpais")
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Mount Tamalpais'")).firstMatch.tap()
        waitFor("Average")
        try check("a drive")
        press("Share")
        waitFor("Picture of")
        try check("share")

        let list = XCTAttachment(string: problems.joined(separator: "\n"))
        list.name = "accessibility"
        list.lifetime = .keepAlways
        add(list)
        XCTAssertTrue(problems.isEmpty, "\(problems.count) problems:\n" + problems.joined(separator: "\n"))
    }

    func testTheLargestLetters() {
        open(.largest, "-freshStart")
        waitFor("Start a drive")
        picture("large-01-first-open")
        XCTAssertTrue(app.buttons["Start a drive"].isHittable)
        open(.largest, "-freshStart", "-parked")
        waitFor("Looks right")
        picture("large-08-saved-for-you")
        XCTAssertTrue(app.buttons["Looks right"].isHittable)
        open(.largest, "-demo", "21")
        waitFor("11 older drives")
        picture("large-15-map")
        XCTAssertFalse(app.descendants(matching: .any)["total"].firstMatch.frame.insetBy(dx: -4, dy: 0).intersects(app.buttons["Settings"].frame), "the sign and the buttons need room")
        XCTAssertLessThanOrEqual(app.buttons["Settings"].frame.maxX, app.frame.maxX - 10)
        XCTAssertTrue(app.buttons["Start a drive"].isHittable)
        app.descendants(matching: .any)["card"].firstMatch.tap()
        waitFor("Subscribe for $4.99 a month")
        picture("large-16-pay")
        press("Close")
        press("Your road sign")
        waitFor("Point Reyes, ")
        picture("large-20-road-sign")
        press("Close")
        press("Road posters")
        waitFor("Poster of")
        picture("large-19-road-posters")
        XCTAssertTrue(app.buttons["Share poster"].isHittable)
        press("Close")
        press("Settings")
        waitFor("Export all drives")
        picture("large-18-settings")
        open(.largest, "-demo", "10")
        waitFor("10 drives")
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Highway 1 loop'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        waitFor("Average")
        picture("large-14-drive")
        press("Share")
        waitFor("Picture of")
        picture("large-11-share")
    }

    /// Where the clock is on top, a tap on it scrolls up. On an iPhone Duo's cover screen it is at the side.
    func testATapOnTheClockScrollsUp() throws {
        // On the right, because coming from another app there can be a way back to it on the left, right under the clock.
        XCUIApplication(bundleIdentifier: "com.apple.Preferences").terminate()
        XCUIDevice.shared.press(.home)
        open(.normal, "-demo", "21")
        waitFor("11 older drives")
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Highway 1 loop'")).firstMatch, list = app.scrollViews.firstMatch
        if app.frame.width / app.frame.height > 0.6 { throw XCTSkip("the clock is at the side here") }
        for _ in 0..<3 { list.swipeUp() }
        XCTAssertFalse(first.exists && first.isHittable)
        app.coordinate(withNormalizedOffset: .init(dx: 0.8, dy: 0.02)).tap()
        let limit = Date.now + 8
        while !(first.exists && first.isHittable), Date.now < limit { Thread.sleep(forTimeInterval: 0.5) }
        picture("tapped-the-clock")
        XCTAssertTrue(first.exists && first.isHittable, "the list stayed where it was")
    }

    /// On an iPhone Duo's cover screen a tap on the top row could scroll the page instead. One tap has to be enough everywhere.
    func testOneTapClosesAScrolledPage() {
        open(.largest, "-demo", "21")
        waitFor("11 older drives")
        app.scrollViews.firstMatch.swipeUp()
        app.buttons["Road posters"].firstMatch.tap()
        waitFor("Poster of")
        app.scrollViews.containing(.staticText, identifier: "Style").firstMatch.swipeUp()
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Share poster"].waitForNonExistence(timeout: 5), "road posters stayed open")
        app.buttons["Your road sign"].firstMatch.tap()
        waitFor("Point Reyes, ")
        app.scrollViews.containing(NSPredicate(format: "label CONTAINS 'Point Reyes, '")).firstMatch.swipeUp()
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Share"].waitForNonExistence(timeout: 5), "the road sign stayed open")
        // Here the button scrolls along, so only a little.
        app.buttons["Settings"].firstMatch.tap()
        waitFor("Export all drives")
        let page = app.scrollViews.containing(.staticText, identifier: "Distance").firstMatch
        page.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.6)).press(forDuration: 0.05, thenDragTo: page.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.57)), withVelocity: .slow, thenHoldForDuration: 0.3)
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Distance"].waitForNonExistence(timeout: 5), "the settings stayed open")
    }

    /// Saying no first, then changing one's mind in Settings.
    func testAllowingLocationLater() throws {
        app.resetAuthorizationStatus(for: .location)
        open(.normal, "-freshStart")
        press("Start a drive")
        waitFor("draws the line")
        try check("why location")
        press("Continue")
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(phone.buttons["Don’t Allow"].waitForExistence(timeout: 10))
        phone.buttons["Don’t Allow"].tap()
        press("Open Settings")
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        func row(_ name: String) -> XCUIElement { settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch }
        let location = row("Location")
        if !location.waitForExistence(timeout: 10) {
            // On iOS 27.2 the simulator's list of apps is empty. Then only iOS 26 and a real iPhone can show this.
            if #available(iOS 27, *) { throw XCTSkip("Settings on this simulator doesn't list any app") }
            // A simulator can open Settings at the top and not at our page. Then walk there: Apps, Roadquilt.
            for name in ["Apps", "Roadquilt"] {
                for _ in 0..<6 where !(row(name).exists && row(name).isHittable) { settings.swipeUp() }
                row(name).tap()
            }
        }
        XCTAssertTrue(location.waitForExistence(timeout: 20))
        location.tap()
        let allow = settings.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'While Using'")).firstMatch
        XCTAssertTrue(allow.waitForExistence(timeout: 10))
        allow.tap()
        app.activate()
        press("Start a drive")
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10), "it should not ask again")
        picture("03c-allowed-later")
        press("End drive")
        press("Stop without saving")
        XCTAssertTrue(app.buttons["Start a drive"].waitForExistence(timeout: 10))
    }
}

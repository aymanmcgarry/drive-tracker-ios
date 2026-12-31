import CoreLocation
import StoreKitTest
import XCTest

/// One screen at a time: everything it shows, keeps and opens. ci/broken_lines.py breaks the lines of these screens and sees that a test here notices.
final class ScreenTests: Walk {
    private let green = (11, 122, 70)

    private func see(_ part: String, _ message: String = "", line: UInt = #line) {
        XCTAssertTrue(text(part).waitForExistence(timeout: 15), "never saw \(part). \(message)", line: line)
    }

    /// For words that are also on the page behind a sheet.
    private func seeInFront(_ words: String, line: UInt = #line) {
        see(words, line: line)
        let all = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", words)).allElementsBoundByIndex
        XCTAssertTrue(all.contains { $0.isHittable }, "\(words) is only on the page behind this one", line: line)
    }

    private func value(_ part: String) -> String { text(part).value as? String ?? "" }

    private func isPicked(_ name: String) -> Bool {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).allElementsBoundByIndex.contains { $0.isSelected }
    }

    /// A picture on the page as it looks now, once it has settled.
    private func look(_ part: String) -> XCUIScreenshot {
        see(part)
        Thread.sleep(forTimeInterval: 2)
        return text(part).screenshot()
    }

    private var hides: XCUIElement { app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Hide'")).firstMatch }

    private func flip() {
        XCTAssertTrue(hides.waitForExistence(timeout: 10))
        for _ in 0..<3 where !hides.isHittable { app.swipeUp() }
        let knob = hides.switches.firstMatch
        (knob.exists ? knob : hides).tap()
    }

    private func openDrive(_ name: String) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS ' mi'", name)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        for _ in 0..<8 where !row.isHittable { app.scrollViews.firstMatch.swipeUp() }
        row.tap()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 10))
    }

    /// The price opens by itself once, after the first drive someone looked at.
    private func closeDrive() {
        tap("Back")
        guard app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 6) else { return }
        tap("Close")
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForNonExistence(timeout: 5))
    }

    // MARK: Posters

    /// Looking is free, so gray drives count and every month is there.
    func testEveryMonthHasItsPoster() {
        openWithoutAPlan()
        tap("Road posters")
        see("Poster of December, Night drive", "the newest month and style come first")
        XCTAssertEqual(value("Poster of"), "10 drives, 128 miles")
        XCTAssertTrue(isPicked("December"))
        XCTAssertFalse(isPicked("November"))
        XCTAssertFalse(text("This is an example").exists)
        let december = look("Poster of").pngRepresentation
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'November'")).firstMatch.tap()
        see("Poster of November, Night drive")
        XCTAssertEqual(value("Poster of"), "11 drives, 156 miles", "all of them, although they are gray")
        XCTAssertTrue(isPicked("November"))
        XCTAssertFalse(isPicked("December"))
        XCTAssertNotEqual(look("Poster of").pngRepresentation, december)
    }

    func testAPosterFollowsEveryChoice() {
        open("-demo", "10")
        tap("Road posters")
        see("Poster of December, Night drive")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'November'")).firstMatch.exists)
        see("Cuts the first and last half mile of every drive")
        XCTAssertTrue(isPicked("Night drive"))
        XCTAssertFalse(isPicked("Highway sign"))
        XCTAssertEqual(app.buttons["Night drive"].firstMatch.value as? String, "New")
        XCTAssertNotEqual(app.buttons["Highway sign"].firstMatch.value as? String, "New")
        let night = look("Poster of").pngRepresentation
        XCTAssertLessThan(share(of: green, in: app.buttons["Night drive"].firstMatch.screenshot()), 1000, "the small ones show their own style")
        XCTAssertGreaterThan(share(of: green, in: app.buttons["Highway sign"].firstMatch.screenshot()), 2000)
        tap("Highway sign")
        see("Poster of December, Highway sign")
        XCTAssertTrue(isPicked("Highway sign"))
        XCTAssertFalse(isPicked("Night drive"))
        let sign = look("Poster of")
        XCTAssertNotEqual(sign.pngRepresentation, night)
        XCTAssertGreaterThan(share(of: green, in: sign), 2000)
        flip()
        XCTAssertNotEqual(look("Poster of").pngRepresentation, sign.pngRepresentation, "the ends of the drives are back")
        see("Poster of December, Highway sign")
    }

    // MARK: Sharing

    /// One choice for the whole app, kept for the next time.
    func testHidingTheEndsIsKeptEverywhere() {
        open("-demo", "10")
        openDrive("Mount Tamalpais")
        tap("Share")
        XCTAssertEqual(hides.value as? String, "1", "home is hidden until the person says otherwise")
        flip()
        XCTAssertEqual(hides.value as? String, "0")
        open("-demo", "10", "-again")
        openDrive("Mount Tamalpais")
        tap("Share")
        XCTAssertTrue(hides.waitForExistence(timeout: 10))
        XCTAssertEqual(hides.value as? String, "0", "the choice was gone after closing the app")
        tap("Close")
        closeDrive()
        tap("Settings")
        XCTAssertTrue(hides.waitForExistence(timeout: 10))
        XCTAssertEqual(hides.value as? String, "0")
        flip()
        tap("Close")
        tap("Road posters")
        XCTAssertTrue(hides.waitForExistence(timeout: 10))
        XCTAssertEqual(hides.value as? String, "1", "the switch in Settings counts here")
        flip()
        tap("Close")
        tap("Settings")
        XCTAssertTrue(hides.waitForExistence(timeout: 10))
        XCTAssertEqual(hides.value as? String, "0", "and the one here counts in Settings")
    }

    func testThePictureOfADrive() {
        open("-demo", "10")
        openDrive("Mount Tamalpais")
        tap("Share")
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 5))
        let hidden = look("Picture of Mount Tamalpais")
        XCTAssertEqual(value("Picture of"), "10.7 miles, 38 minutes")
        see("Cuts the first and last half mile")
        XCTAssertTrue(isPicked("Green"))
        XCTAssertFalse(isPicked("Red"))
        XCTAssertGreaterThan(share(of: green, in: hidden), 1000)
        flip()
        Thread.sleep(forTimeInterval: 3)
        let whole = look("Picture of")
        XCTAssertNotEqual(whole.pngRepresentation, hidden.pngRepresentation, "the ends are on the picture now")
        tap("Red")
        XCTAssertTrue(isPicked("Red"))
        XCTAssertFalse(isPicked("Green"))
        let red = look("Picture of")
        XCTAssertLessThan(share(of: green, in: red), 500, "the picture follows the color")
        XCTAssertGreaterThan(share(of: (217, 41, 28), in: red, top: 0.7), 50, "and so does the road on it")
        app.buttons.matching(identifier: "Share").allElementsBoundByIndex.last { $0.isHittable }?.tap()
        see("Save Image", "Apple's page for sending it")
    }

    func testADriveTooShortToHide() {
        open("-freshStart", "-short")
        openDrive("Corner store")
        tap("Share")
        see("This drive is too short to hide your home.")
        XCTAssertFalse(app.buttons.matching(identifier: "Share").allElementsBoundByIndex.contains { $0.isHittable && $0.isEnabled }, "there is no picture to send")
        flip()
        see("Picture of Corner store")
        flip()
        see("This drive is too short to hide your home.")
        tap("Close")
        closeDrive()
        tap("Road posters")
        see("These drives are too short to hide your home.")
        XCTAssertEqual(value("Poster of"), "1 drive, 0.8 miles")
        flip()
        see("Cuts the first and last half mile of every drive")
    }

    // MARK: While driving and right after

    /// In the middle of a drive that began twelve and a half minutes ago and has stood still for three.
    private func openStandingStill() throws {
        try allowLocation()
        open("-freshStart", "-underWay")
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 20))
    }

    private func allowLocation() throws {
        if #available(iOS 26, *) {} else { throw XCTSkip("Only the iOS 26 simulator stands where it is told") }
        app.resetAuthorizationStatus(for: .location)
        let place = CLLocationCoordinate2D(latitude: 37.87998, longitude: -122.51577)
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(coordinate: place, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5, course: 0, speed: 0, timestamp: Date()))
        open("-freshStart")
        tap("Start a drive")
        tap("Continue")
        XCTAssertTrue(phone.buttons["Allow While Using App"].waitForExistence(timeout: 10))
        phone.buttons["Allow While Using App"].tap()
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10))
    }

    private var price: XCUIElement { app.buttons["Subscribe for $4.99 a month"] }

    /// Everything free, pressed by someone who never paid and has more than ten drives.
    func testEverythingFreeWithGrayDrives() throws {
        try allowLocation()
        openWithoutAPlan()
        tap("Start a drive")
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10), "recording is free")
        XCTAssertFalse(price.exists)
        tap("End drive")
        tap("Stop without saving")
        see("21 drives")
        openDrive("Mount Tamalpais")
        tap("Rename")
        XCTAssertTrue(app.textFields["Drive name"].waitForExistence(timeout: 10))
        tap("Cancel")
        tap("Share")
        see("Picture of Mount Tamalpais")
        app.buttons.matching(identifier: "Share").allElementsBoundByIndex.last { $0.isHittable }?.tap()
        see("Save Image", "sending a drive is free")
        open("-demo", "21")
        see("21 drives")
        tap("Settings")
        tap("Export all drives, free")
        see("Save to Files", "taking everything along is free")
        // The next drive is the twenty-second, and that is free too, down to its picture.
        open("-demo", "21", "-underWay")
        tap("End drive")
        tap("End and save")
        XCTAssertTrue(app.buttons["Share this drive"].waitForExistence(timeout: 10))
        tap("Share this drive")
        see("Picture of")
        tap("Close")
        tap("Done")
        // The car stood still for three minutes before the end, so this is the one time the price opens by itself. It can be closed.
        if price.waitForExistence(timeout: 6) { tap("Close") }
        see("22 drives")
        see("12 older drives")
    }

    /// The two buttons for an automation with the car, pressed for real by Demo.swift. What they do is wired up when the app starts.
    func testTheShortcuts() throws {
        try allowLocation()
        open("-freshStart", "-underWay", "-endShortcut")
        XCTAssertTrue(app.buttons["Share this drive"].waitForExistence(timeout: 25), "the drive ends without a tap")
        see("Miles, 4.9")
        XCTAssertTrue(text("Sausalito to Mill Valley").waitForExistence(timeout: 40), "and gets the towns it passed: \(app.buttons["name"].firstMatch.label)")
        tap("Done")
        see("1 drive")
        // A finished drive is still on the screen when the next one starts. It is saved, so its page can go.
        open("-freshStart", "-parked", "-startShortcut")
        see("Saved for you")
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 25), "and starts without one")
        tap("End drive")
        tap("Stop without saving")
        see("1 drive")
        XCTAssertFalse(text("Saved for you").exists)
    }

    /// What the card on the Lock Screen and the black island really draw, read from the screen.
    func testTheLockScreenCard() throws {
        if model.contains("Duo") { throw XCTSkip("This simulator doesn't lock") }
        try openStandingStill()
        Thread.sleep(forTimeInterval: 3)
        let hasIsland = !["SE", "iPad"].contains(where: model.contains)
        // The time it shows, in minutes, on the same line as other words of the card. The big clock of the phone is somewhere else.
        func clock(_ seen: [(words: String, place: CGRect)], beside: (String) -> Bool) -> Int? {
            guard let line = seen.first(where: { beside($0.words) })?.place else { return nil }
            let near = seen.filter { abs($0.place.midY - line.midY) < 0.05 }.map(\.words).joined(separator: " ")
            return near.range(of: "[0-9]+:[0-9]{2}", options: .regularExpression).flatMap { Int(near[$0].split(separator: ":")[0]) }
        }
        XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
        Thread.sleep(forTimeInterval: 2)
        XCUIDevice.shared.press(.home)
        waitToRead("the miles") { $0.contains { $0.words.contains("4.9 miles") } }
        waitToRead("the clock, twelve and a half minutes after the start") { (12...14).contains(clock($0) { $0.contains("Recording") } ?? 0) }
        keep("25-lock-screen-card")
        let shot = XCUIScreen.main.screenshot(), place = try XCTUnwrap(read(shot).first { $0.words.contains("4.9 miles") }).place
        let picture = shot.image.cgImage!, width = CGFloat(picture.width), height = CGFloat(picture.height)
        let corner = try XCTUnwrap(picture.cropping(to: CGRect(x: 0.72 * width, y: place.minY * height, width: 0.22 * width, height: place.height * height)))
        XCTAssertGreaterThan(share(of: (255, 255, 255), in: corner), 100, "the road so far")
        // Going up by itself, also with the car standing still.
        let first = clock(read()) { $0.contains("Recording") } ?? 0
        waitToRead("the clock goes on", seconds: 75) { clock($0) { $0.contains("Recording") } == first + 1 }

        phone.swipeUp()
        app.activate()
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10))
        guard hasIsland else { return }
        XCUIDevice.shared.press(.home)
        keep("26-island", after: 3)
        waitToRead("the miles in the island") { $0.contains { $0.words.contains("4.9") && $0.place.maxY < 0.08 } }
        phone.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.035)).press(forDuration: 1.5)
        waitToRead("the miles in the open island") { $0.contains { $0.words.contains("4.9 miles") } }
        waitToRead("the clock in the open island") { seen in seen.contains { $0.place.midY < 0.2 && $0.words.range(of: "^1[2-6]:[0-9]{2}$", options: .regularExpression) != nil } }
        keep("27-open-island", after: 0)
    }

    /// Driven without internet. Once there is some, Apple says which towns it went through.
    func testADriveGetsItsTowns() {
        open("-demo", "1", "-unnamed")
        see("2 drives")
        XCTAssertTrue(text("Sausalito to Mill Valley").waitForExistence(timeout: 40), app.buttons.allElementsBoundByIndex.map(\.label).joined(separator: " | "))
    }

    func testARoughPlaceIsNotEnough() {
        open("-freshStart", "-notExact")
        see("Location is\nnot exact")
        XCTAssertTrue(text("turn on Precise Location").exists)
        tap("Look around first")
        see("This is an example")
    }

    /// A green sign, a brown one, a blue one, and the older ones gray.
    func testTheColorsOfTheRows() {
        openWithoutAPlan()
        func isOn(_ name: String, _ color: (Int, Int, Int)) {
            let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS ' mi'", name)).firstMatch
            // Two rows at a time, so none is passed over.
            let list = app.scrollViews.firstMatch, low = list.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.8)), high = low.withOffset(.init(dx: 0, dy: -90))
            let bottom = app.buttons["Start a drive"].firstMatch.frame.minY // a row that only peeks out over it doesn't count
            for _ in 0..<16 where !(row.exists && row.isHittable && row.frame.maxY < bottom) { low.press(forDuration: 0.05, thenDragTo: high, withVelocity: .slow, thenHoldForDuration: 0.3) }
            Thread.sleep(forTimeInterval: 1)
            XCTAssertGreaterThan(share(of: color, in: row.screenshot()), 4000, name)
        }
        isOn("Highway 1 loop", green)
        isOn("Mount Tamalpais", (122, 74, 30))
        isOn("To work", (18, 87, 214))
        isOn("Point Reyes", (102, 110, 107))
    }

    // MARK: The price page

    @MainActor
    func testThePricePageWithoutTheStore() async throws {
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        openWithoutAPlan()
        app.descendants(matching: .any)["card"].firstMatch.tap()
        see("it can’t be reached right now")
        XCTAssertFalse(price.exists)
        try await store.setSimulatedError(nil, forAPI: .loadProducts)
        tap("Try again")
        XCTAssertTrue(price.waitForExistence(timeout: 20))
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        tap("Subscribe for $4.99 a month")
        see("The purchase didn’t go through.")
        app.alerts.buttons["OK"].tap()
        XCTAssertTrue(price.waitForExistence(timeout: 5))
        XCTAssertTrue(price.isEnabled, "it can be tried again")
    }

    /// "Start with your car" sends people to Apple's Shortcuts app. The words it says have to be there, and iOS 27 has others than iOS 26.
    func testApplesShortcutsAppHasTheseSteps() throws {
        if model.contains("Duo") || model.contains("iPad") { throw XCTSkip("Shortcuts is laid out differently here, and its words are the same") }
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        open("-freshStart") // so the iPhone knows our two buttons
        shortcuts.terminate()
        shortcuts.launch()
        var number = 0
        // Everything on the page at one moment, because this app moves a lot and asking again for one thing often finds it gone.
        func all() -> [(words: String, frame: CGRect)] {
            func inside(_ part: XCUIElementSnapshot) -> [(words: String, frame: CGRect)] {
                [(part.label.isEmpty ? part.value as? String ?? "" : part.label, part.frame)] + part.children.flatMap(inside)
            }
            return (try? shortcuts.snapshot()).map(inside)?.filter { !$0.words.isEmpty && $0.frame.width > 0 } ?? []
        }
        func look() {
            Thread.sleep(forTimeInterval: 3)
            number += 1
            keep("28-shortcuts-\(number)", after: 0)
            print("SHORTCUTS \(number): " + all().map(\.words).joined(separator: " | ").replacingOccurrences(of: "\n", with: " "))
        }
        func find(_ name: String) -> CGRect? {
            let screen = shortcuts.windows.firstMatch.frame.insetBy(dx: 0, dy: 30)
            return all().last { ($0.words == name || $0.words.hasPrefix(name + ",")) && screen.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }?.frame
        }
        func press(_ names: String..., line: UInt = #line) {
            let limit = Date.now + 12
            repeat {
                for name in names {
                    guard let place = find(name) else { continue }
                    shortcuts.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: place.midX, dy: place.midY)).tap()
                    return look()
                }
                Thread.sleep(forTimeInterval: 1)
            } while Date.now < limit
            XCTFail("none of \(names) among \(all().map(\.words))", line: line)
        }
        // Rows further down say they are where they aren't, so this one goes by what can be read on the screen.
        func scrollAndPress(_ name: String, line: UInt = #line) {
            for _ in 0..<10 {
                if let place = read().first(where: { $0.words == name })?.place, place.midY < 0.8 {
                    shortcuts.coordinate(withNormalizedOffset: .init(dx: place.midX, dy: place.midY)).tap()
                    return look()
                }
                shortcuts.swipeUp(velocity: .slow)
                Thread.sleep(forTimeInterval: 1)
            }
            XCTFail("no \(name) among \(read().map(\.words))", line: line)
        }
        look()
        if find("Continue") != nil { press("Continue") }
        if #available(iOS 27, *) {
            press("New Shortcut")
            // An iPhone with Apple Intelligence asks for a description first. Edit, in the corner, leads to the actions, but it has no name to find it by.
            if find("Automation") == nil {
                shortcuts.coordinate(withNormalizedOffset: .init(dx: 0.89, dy: 0.103)).tap()
                look()
            }
            press("Automation")
            // CarPlay and the actions of other apps are only there on a real iPhone, so this stops where one searches for Roadquilt.
            scrollAndPress("Airplane Mode")
            XCTAssertTrue(all().contains { $0.words.hasPrefix("Search") }, "\(all().map(\.words))")
        } else {
            press("Automation")
            press("New Automation")
            scrollAndPress("Bluetooth") // CarPlay is only in the list of a real iPhone
            press("Run Immediately")
        }
    }

    /// Terms, privacy and help each lead to their own page.
    func testWhereTheLinksLead() {
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        // All at one moment, because Safari's fields come and go.
        func fields(_ part: XCUIElementSnapshot) -> [String] {
            (part.elementType == .textField ? [part.value as? String ?? ""] : []) + part.children.flatMap(fields)
        }
        func leads(_ link: String, to page: String, line: UInt = #line) {
            safari.terminate()
            app.activate()
            Thread.sleep(forTimeInterval: 2) // a page that is still closing has links too
            let all = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND elementType IN %@", link, [XCUIElement.ElementType.link, .button].map(\.rawValue)))
            XCTAssertTrue(all.firstMatch.waitForExistence(timeout: 10), line: line)
            for _ in 0..<4 where !all.allElementsBoundByIndex.contains(where: \.isHittable) { app.swipeUp() }
            all.allElementsBoundByIndex.last { $0.isHittable }?.tap()
            XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20), "\(link) went nowhere", line: line)
            Thread.sleep(forTimeInterval: 3)
            // The bar shows only the site. Touched, it shows the whole address.
            let bar = safari.descendants(matching: .any).matching(NSPredicate(format: "identifier IN {'Address', 'TabBarItemTitle', 'URL'} OR label == 'Address'")).firstMatch
            _ = bar.waitForExistence(timeout: 20)
            var address = ""
            for _ in 0..<4 where !address.contains("jobcatcherapp.com/") { // while the page still loads, a touch can go by
                if bar.exists, bar.isHittable {
                    bar.tap()
                } else if let place = read().first(where: { $0.words.contains("jobcatcherapp.com") })?.place { // on an iPad it can have no name
                    safari.coordinate(withNormalizedOffset: .init(dx: place.midX, dy: place.midY)).tap()
                }
                Thread.sleep(forTimeInterval: 2)
                address = (try? safari.snapshot()).map(fields)?.joined(separator: " ") ?? ""
                // On an iPad the field can keep only the site for itself while the whole address is on the screen.
                if !address.contains("jobcatcherapp.com/") { address += read().map { $0.words.filter { !" |".contains($0) } }.joined(separator: " ") }
            }
            XCTAssertTrue(address.contains("jobcatcherapp.com/" + page), "\(link) leads to \(address)", line: line)
        }
        open("-demo", "10")
        tap("Settings")
        leads("Help and contact", to: "support/roadquilt")
        app.activate()
        tap("Privacy and terms")
        leads("Full privacy policy", to: "privacy/roadquilt")
        leads("Terms of use", to: "terms")
        openWithoutAPlan()
        app.descendants(matching: .any)["card"].firstMatch.tap()
        leads("Terms", to: "terms")
        app.activate()
        tap("Privacy")
        see("We have no server and no account")
    }

    private func minutes() -> Int {
        let label = text(" minutes").label
        return label.range(of: "[0-9]+ minutes", options: .regularExpression).flatMap { Int(label[$0].split(separator: " ")[0]) } ?? 0
    }

    func testTimeGoesOnInATrafficJam() throws {
        try openStandingStill()
        see("4.9")
        XCTAssertTrue(text("miles").exists)
        XCTAssertFalse(text("Put your phone away").exists)
        let first = minutes()
        XCTAssertTrue((11...13).contains(first), "\(first) minutes, and it began twelve and a half ago")
        let picture = XCUIScreen.main.screenshot()
        XCTAssertGreaterThan(share(of: green, in: picture, top: 0.5), 40, "the road so far and the car are on the map")
        keep("24-standing-still", after: 3)
        let limit = Date.now + 80
        while minutes() == first, Date.now < limit { Thread.sleep(forTimeInterval: 2) }
        XCTAssertEqual(minutes(), first + 1, "the clock on the sign stood still with the car")
        tap("End drive")
        see("End this drive?")
        see("4.9 miles, 1")
        tap("Keep recording")
        XCTAssertTrue(app.buttons["End and save"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["End drive"].exists)
    }

    func testRightAfterADrive() throws {
        try openStandingStill()
        tap("End drive")
        tap("End and save")
        XCTAssertTrue(app.buttons["Share this drive"].waitForExistence(timeout: 10))
        see("Miles, 4.9")
        XCTAssertTrue(text("Hours, 0:1").exists)
        XCTAssertTrue(text("Average mph").exists)
        XCTAssertFalse(text("Saved for you").exists)
        keep("30-saved-drive", after: 1)
        XCTAssertGreaterThan(share(of: green, in: XCUIScreen.main.screenshot(), top: 0.4), 40, "the road is on the map")
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US")
        day.dateFormat = "EEEE, MMMM d"
        XCTAssertTrue(text(day.string(from: Date())).exists, "today")
        app.buttons["name"].firstMatch.tap()
        XCTAssertTrue(app.textFields["Drive name"].waitForExistence(timeout: 10), "the sign opens the name")
        Thread.sleep(forTimeInterval: 2)
        app.textFields["Drive name"].typeText("Slow way home")
        tap("Save")
        see("Slow way home")
        tap("Share this drive")
        see("Picture of Slow way home")
        tap("Close")
        tap("Done")
        see("1 drive")
        see("Slow way home")
        // Location is allowed here, and still a drive from yesterday doesn't go on. It is saved.
        open("-freshStart", "-cutOff")
        see("Saved for you")
        XCTAssertTrue(text("The app was closed, or the phone or its location was turned off.").exists)
    }

    func testWhatTheAppSavedByItself() {
        open("-freshStart", "-parked")
        see("Saved for you")
        XCTAssertTrue(text("The time you sat still is not counted.").exists)
        XCTAssertTrue(text("Miles, 59.4").exists)
        XCTAssertTrue(text("Hours, 2:14").exists)
        XCTAssertFalse(text("Average").exists)
        XCTAssertFalse(app.buttons["Rename"].exists)
        tap("Keep going")
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10), "the same drive goes on")
        see("59.4")
        open("-freshStart", "-cutOff")
        see("Saved for you")
        XCTAssertTrue(text("The app was closed, or the phone or its location was turned off.").exists)
        tap("Looks right")
        see("1 drive")
        XCTAssertFalse(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 3), "no price after something went wrong")
    }

    // MARK: One drive

    func testThePageOfADrive() {
        open("-demo", "10")
        openDrive("Marin Headlands")
        seeInFront("Marin Headlands")
        for part in ["Sunday, December 13", "Hours, 0:34", "Miles, ", "Average mph, "] { XCTAssertTrue(text(part).exists, "no \(part)") }
        Thread.sleep(forTimeInterval: 3)
        XCTAssertGreaterThan(share(of: green, in: XCUIScreen.main.screenshot(), top: 0.4), 40, "the road is on the map")
        tap("Share")
        see("Picture of Marin Headlands")
        tap("Close")
        tap("Delete")
        tap("Keep it")
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5))
        see("Sunday, December 13")
        tap("Delete")
        app.alerts.buttons["Delete"].tap()
        see("9 drives")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Marin Headlands'")).firstMatch.exists)
    }

    func testNamingADrive() {
        open("-demo", "3")
        openDrive("Mount Tamalpais")
        tap("Rename")
        let field = app.textFields["Drive name"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "Mount Tamalpais")
        XCTAssertFalse(text("Suggested from the places you passed.").exists, "the person typed this one")
        Thread.sleep(forTimeInterval: 2)
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertFalse(app.buttons["Save"].isEnabled, "a drive needs a name")
        field.typeText("Never kept")
        XCTAssertTrue(app.buttons["Save"].isEnabled)
        tap("Cancel")
        see("Mount Tamalpais")
        tap("Rename")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        field.typeText("Over the mountain\n")
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "the key on the keyboard saves too")
        see("Over the mountain")
        closeDrive()
        see("Over the mountain", "in the list as well")
        openDrive("Highway 1 loop")
        tap("Rename")
        see("Suggested from the places you passed.")
    }

    /// Nothing driven yet: every page shows the example and says so.
    func testTheExamples() {
        open("-freshStart")
        tap("Look around first")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Highway 1 loop'")).firstMatch.tap()
        see("Miles, 58.9")
        XCTAssertTrue(text("Hours, 2:14").exists)
        XCTAssertTrue(text("This is an example").exists)
        Thread.sleep(forTimeInterval: 3)
        XCTAssertGreaterThan(share(of: green, in: XCUIScreen.main.screenshot(), top: 0.4), 40, "the road is on the map")
        tap("Share")
        see("Picture of Highway 1 loop")
        tap("Close")
        tap("Back")
        tap("Your road sign")
        see("Stinson Beach, 24 miles")
        seeInFront("This is an example. Your own drives will show here.")
        XCTAssertFalse(app.buttons["Share"].exists, "it isn't theirs")
        tap("Close")
        tap("Road posters")
        see("Poster of")
        XCTAssertEqual(value("Poster of"), "1 drive, 58.9 miles")
        seeInFront("This is an example. Your own drives will show here.")
    }

    func testTheRoadSignIsTheirs() {
        openWithoutAPlan()
        tap("Your road sign")
        see("San Rafael, 28 miles")
        see("The farthest places you drove to")
        XCTAssertFalse(text("This is an example").exists)
        tap("Share")
        see("Save Image", "Apple's page for sending it")
    }

    /// Drives that got their name from Apple show the town they reached.
    func testTheTownsOnTheRoadSign() {
        openWithoutAPlan()
        tap("Your road sign")
        XCTAssertTrue(text("Bolinas, 26 miles").waitForExistence(timeout: 40), "Highway 1 loop got as far as Bolinas")
        XCTAssertFalse(text("Highway 1 loop, 26 miles").exists)
    }

    // MARK: Settings

    /// Picked in Settings, and then every page has it.
    func testKilometersOnADrive() {
        open("-demo", "10")
        pickKilometers()
        see("206 km")
        openDriveInKilometers()
        see("Kilometers, 17.2")
        XCTAssertTrue(text("Average km/h, 27").exists)
        tap("Share")
        see("Cuts the first and last 800 m")
        see("Picture of")
        XCTAssertEqual(value("Picture of"), "17.2 km, 38 minutes")
        open("-demo", "10", "-again")
        see("206 km", "the choice was gone after closing the app")
    }

    private func openDriveInKilometers() {
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mount Tamalpais' AND label CONTAINS ' km'")).firstMatch.tap()
    }

    private func pickKilometers() {
        tap("Settings")
        tap("Miles")
        tap("Kilometers")
        XCTAssertTrue(app.buttons["Kilometers"].waitForExistence(timeout: 5), "Settings says it too")
        XCTAssertTrue(app.buttons["Miles"].waitForNonExistence(timeout: 5))
        tap("Close")
    }

    func testKilometersOnPicturesAndSigns() {
        open("-demo", "21")
        see("21 drives")
        pickKilometers()
        tap("Road posters")
        see("Poster of")
        XCTAssertEqual(value("Poster of"), "10 drives, 206 km")
        see("Cuts the first and last 800 m of every drive")
        tap("Close")
        tap("Your road sign")
        see("San Rafael, 46 km")
    }

    func testKilometersWhileDriving() throws {
        try openStandingStill()
        open("-freshStart", "-underWay", "-inKilometers")
        see("End drive")
        XCTAssertTrue(text("km").exists)
        XCTAssertFalse(text("4.9").exists)
        tap("End drive")
        see("8.0 km, 1", "on the page that asks, not only on the sign behind it")
        tap("End and save")
        see("Kilometers, 8.0")
        open("-freshStart", "-parked", "-inKilometers")
        see("Kilometers, 95.6")
        open("-freshStart", "-inKilometers")
        tap("Look around first")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Highway 1 loop'")).firstMatch.tap()
        see("Kilometers, 94.8")
    }

    func testEveryRowOfSettingsOpensItsPage() {
        open("-demo", "10")
        tap("Settings")
        tap("Your road sign")
        see("The farthest places you drove to")
        tap("Close")
        tap("Road posters")
        see("Poster of December")
        tap("Close")
        tap("Add the Lock Screen button")
        see("Start from the Lock Screen")
        see("1, Lock your iPhone, then touch and hold the Lock Screen.")
        see("4, Tap the plus, search for Roadquilt and pick Start a drive.")
        XCTAssertFalse(text("it can ask you to unlock it first").exists)
        tap("Got it")
        tap("Start with your car")
        if #available(iOS 27, *) {
            see("1, Open the Shortcuts app and tap the plus. If you see Edit, tap it.")
            see("3, Search for Roadquilt and add Start a drive.")
        } else {
            see("1, Open the Shortcuts app and tap Automation.")
            see("2, Make a new automation, then pick CarPlay, or Bluetooth and your car.")
            see("3, Pick Run Immediately, then add Start a drive from Roadquilt.")
        }
        keep("29-car-steps", after: 1)
        see("If your iPhone is locked, it can ask you to unlock it first.")
        tap("Close")
        tap("Privacy and terms")
        see("We have no server and no account")
        for link in ["Full privacy policy", "Terms of use"] { XCTAssertTrue(text(link).exists, "no \(link)") }
        tap("Close")
        text("Free opens your latest 10 drives").tap()
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 15))
    }

    func testTheWaysOutOfSettings() {
        open("-demo", "10")
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari"), mail = XCUIApplication(bundleIdentifier: "com.apple.mobilemail")
        for row in ["Help and contact", "Send feedback"] {
            safari.terminate()
            app.activate()
            if !app.buttons["Restore purchase"].exists { tap("Settings") }
            for _ in 0..<3 where !(app.buttons[row].exists && app.buttons[row].isHittable) { app.swipeUp() }
            tap(row)
            // Without an email account, feedback goes to the help page.
            XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20) || mail.state == .runningForeground, "\(row) went nowhere")
        }
        app.activate()
        tap("Export all drives, free")
        see("Roadquilt", "the file to send")
        XCTAssertTrue(text("Save to Files").waitForExistence(timeout: 10))
    }

    func testDeletingEverythingAsksFirst() {
        open("-demo", "3")
        tap("Settings")
        let delete = app.buttons["Delete everything"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 10))
        for _ in 0..<4 where !delete.isHittable { app.swipeUp() }
        delete.tap()
        see("Your drives and the map can’t be brought back.")
        XCTAssertFalse(text("This doesn’t cancel your plan.").exists, "there is none")
        app.alerts.buttons["Keep them"].tap()
        tap("Close")
        see("3 drives")
        tap("Settings")
        for _ in 0..<4 where !delete.isHittable { app.swipeUp() }
        delete.tap()
        app.alerts.buttons["Delete everything"].tap()
        XCTAssertTrue(app.buttons["Look around first"].waitForExistence(timeout: 10))
        open("-demo", "3", "-again")
        XCTAssertTrue(app.buttons["Look around first"].waitForExistence(timeout: 20), "gone for good")
    }

    /// When something can't be saved or deleted, the app says so on every page where that can happen, and the drive is still there.
    func testWhatCantBeDoneIsSaid() {
        func isTold(_ words: String) {
            XCTAssertTrue(app.alerts["Something went wrong"].waitForExistence(timeout: 10), words)
            see(words)
            app.alerts.buttons["OK"].tap()
            XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5), "told once")
        }
        open("-demo", "3", "-stuck")
        openDrive("Mount Tamalpais")
        tap("Rename")
        let field = app.textFields["Drive name"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        field.typeText("Over the mountain\n")
        isTold("There is no room left on this iPhone to save the drive.")
        see("Mount Tamalpais")
        tap("Delete")
        app.alerts.buttons["Delete"].tap()
        isTold("This drive couldn’t be deleted.")
        XCTAssertFalse(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 4), "no price right after bad news")
        see("3 drives")
        tap("Settings")
        let delete = app.buttons["Delete everything"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 10))
        for _ in 0..<4 where !delete.isHittable { app.swipeUp() }
        delete.tap()
        app.alerts.buttons["Delete everything"].tap()
        isTold("Some drives couldn’t be deleted.")
        see("3 drives")
    }
}

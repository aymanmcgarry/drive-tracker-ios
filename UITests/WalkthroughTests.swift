import CoreLocation
import StoreKitTest
import XCTest

/// Walks through the app like a person and keeps a picture of every step.
final class WalkthroughTests: Walk {
    /// Moves the phone along a real road, one reading a second.
    private func move(_ range: ClosedRange<Int>) {
        for step in range {
            // The iOS 18 simulator hands over the first place set from here and none after it, also to Apple's own live updates.
            // There ci/devices.sh drives a route from outside instead.
            guard #available(iOS 26, *) else { Thread.sleep(forTimeInterval: 1); continue }
            let share = Double(step) / 60
            let spot = CLLocationCoordinate2D(latitude: 37.8078 + 0.0262 * share, longitude: -122.4750 - 0.0050 * share)
            XCUIDevice.shared.location = XCUILocation(location: CLLocation(coordinate: spot, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5, course: 350, speed: 28, timestamp: Date()))
            Thread.sleep(forTimeInterval: 1)
        }
    }

    /// The whole thing for real: permission, GPS, a locked phone, ending, renaming, sharing.
    func testARealDrive() throws {
        // The iOS 18.5 and 18.6 simulators pass on one place and then nothing. 18.4 passes on the whole route.
        if #available(iOS 26, *) {} else if #available(iOS 18.5, *) { throw XCTSkip("This simulator doesn't move. Run it on 18.4") }
        app.resetAuthorizationStatus(for: .location)
        move(0...0)
        let opened = Date()
        open("-freshStart")
        XCTAssertTrue(app.buttons["Start a drive"].waitForExistence(timeout: 20))
        keep("01-first-open", after: 4)
        tap("Start a drive")
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 10))
        keep("01b-why-location", after: 3)
        tap("Continue")
        XCTAssertTrue(phone.buttons["Allow While Using App"].waitForExistence(timeout: 10))
        keep("02-allow-location")
        phone.buttons["Allow While Using App"].tap()
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10))
        XCTAssertLessThan(Date().timeIntervalSince(opened), 120, "a new person has to be recording within two minutes")
        move(1...2)
        keep("04-recording", after: 2)
        move(3...14)
        keep("06-on-the-way")

        // The phone is locked for part of the drive. It has to keep counting.
        let before = Double(app.staticTexts.allElementsBoundByIndex.compactMap { Double($0.label) }.first ?? 0)
        XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
        move(15...34)
        XCUIDevice.shared.press(.home)
        keep("05-phone-locked", after: 2)
        phone.swipeUp()
        app.activate()
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10))
        keep("06b-after-unlocking")
        move(35...40)
        tap("End drive")
        XCTAssertTrue(app.buttons["End and save"].waitForExistence(timeout: 5))
        XCTAssertTrue(text("miles,").exists)
        keep("07-end")
        tap("End and save")
        XCTAssertTrue(app.buttons["Share this drive"].waitForExistence(timeout: 10))
        keep("09-saved", after: 5)
        // 40 of the 60 steps is about 1.2 miles. Losing the locked part would leave far less.
        let miles = app.staticTexts.allElementsBoundByIndex.compactMap { label in label.label.hasPrefix("Miles") ? Double(label.label.split(separator: " ").last!.trimmingCharacters(in: .letters)) : nil }.first
        XCTAssertGreaterThan(miles ?? 0, 0.9, "before locking: \(before)")

        tap("Rename")
        XCTAssertTrue(app.textFields["Drive name"].waitForExistence(timeout: 5))
        keep("10-rename")
        app.textFields["Drive name"].typeText("Home again")
        tap("Save")
        XCTAssertTrue(app.descendants(matching: .any)["Home again"].firstMatch.waitForExistence(timeout: 5), "typing replaces the suggested name")
        tap("Done")
        XCTAssertTrue(app.descendants(matching: .any)["card"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 3), "no prices right after driving")
        keep("12a-first-drive-on-the-map", after: 3)
        app.descendants(matching: .any)["card"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Got it"].waitForExistence(timeout: 5))
        XCTAssertTrue(text("Start from the Lock Screen").exists)
        keep("13-lock-screen-button")
    }

    /// The person's own app, without any demo: the button starts a drive, the battery dies, and the drive is still there.
    func testADriveSurvivesADeadBattery() throws {
        if #available(iOS 26, *) {} else { throw XCTSkip("Only the iOS 26 simulator moves from here") }
        app.resetAuthorizationStatus(for: .location)
        move(0...0)
        open()
        tap("Start a drive")
        tap("Continue")
        XCTAssertTrue(phone.buttons["Allow While Using App"].waitForExistence(timeout: 10))
        phone.buttons["Allow While Using App"].tap()
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10))
        move(1...20)
        XCTAssertTrue(text("Lock your phone").exists)
        app.terminate() // no goodbye, like a dead battery
        open()
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 20), "the drive is gone")
        move(21...40)
        keep("22-after-a-dead-battery")
        tap("End drive")
        tap("End and save")
        XCTAssertTrue(app.buttons["Share this drive"].waitForExistence(timeout: 10))
        // 40 of the 60 steps is about 1.2 miles, and each half alone 0.6.
        let miles = app.staticTexts.allElementsBoundByIndex.compactMap { $0.label.hasPrefix("Miles") ? Double($0.label.split(separator: " ").last!.trimmingCharacters(in: .letters)) : nil }.first
        XCTAssertGreaterThan(miles ?? 0, 0.9)
        open()
        XCTAssertTrue(text("1 drive").waitForExistence(timeout: 20), "saved for good")
        // From the map it starts again, and nothing is kept of a drive that hardly moved.
        tap("Start a drive")
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10))
        tap("End drive")
        tap("Stop without saving")
        XCTAssertTrue(text("1 drive").waitForExistence(timeout: 10))
        open()
        XCTAssertTrue(text("1 drive").waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["End drive"].exists)
        app.buttons.matching(NSPredicate(format: "label CONTAINS ' mi'")).firstMatch.tap()
        tap("Delete")
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["Start a drive"].waitForExistence(timeout: 10))
    }

    func testSayingNoToLocation() {
        app.resetAuthorizationStatus(for: .location)
        open("-freshStart")
        tap("Start a drive")
        tap("Continue")
        XCTAssertTrue(phone.buttons["Don’t Allow"].waitForExistence(timeout: 10))
        phone.buttons["Don’t Allow"].tap()
        XCTAssertTrue(app.buttons["Open Settings"].waitForExistence(timeout: 10))
        keep("03-location-off", after: 3)
        tap("Look around first")
        XCTAssertTrue(app.buttons["Start a drive"].waitForExistence(timeout: 5))
        keep("03b-look-around", after: 3)
        tap("Your road sign")
        XCTAssertTrue(text("Stinson Beach, ").waitForExistence(timeout: 10), "an example before the first drive")
        keep("03c-example-road-sign")
    }

    func testSavedByItself() {
        open("-freshStart", "-parked")
        XCTAssertTrue(app.buttons["Keep going"].waitForExistence(timeout: 20))
        keep("08-saved-for-you", after: 4)
        checkTime("You parked at ")
        // The price opens by itself after the first drive, and never a second time.
        tap("Looks right")
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 15))
        keep("16b-price-once", after: 2)
        tap("Not now")
        XCTAssertTrue(text("1 drive").waitForExistence(timeout: 5))
        lookAtADrive(" mi")
        XCTAssertFalse(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 5), "only once")
        open("-freshStart", "-cutOff")
        XCTAssertTrue(app.buttons["Looks right"].waitForExistence(timeout: 20))
        keep("08b-cut-off", after: 3)
        checkTime("Recording stopped at ")
    }

    /// The sample drive began a day ago to the minute and took 2 hours 14 minutes. The page has to say when it ended.
    private func checkTime(_ words: String) {
        let label = text(words).label.replacingOccurrences(of: "\u{202f}", with: " ")
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US")
        clock.dateFormat = "h:mm a"
        guard let place = label.range(of: "[0-9]{1,2}:[0-9]{2} [AP]M", options: .regularExpression), let shown = clock.date(from: String(label[place])) else { return XCTFail("no time in \(label)") }
        let minutes = { (date: Date) in Calendar.current.component(.hour, from: date) * 60 + Calendar.current.component(.minute, from: date) }
        let off = abs(minutes(shown) - minutes(Date() + 134 * 60)) % 1440
        XCTAssertLessThan(min(off, 1440 - off), 5, label)
    }

    /// Also after opening and closing a finished drive, and also only once.
    func testThePriceShowsOnceAfterLookingAtADrive() {
        open("-demo", "3")
        XCTAssertTrue(text("3 drives").waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 3)
        lookAtADrive("Mount Tamalpais")
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 15))
        tap("Close")
        XCTAssertTrue(app.buttons["Start a drive"].waitForExistence(timeout: 5))
        lookAtADrive("Mount Tamalpais")
        XCTAssertFalse(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 5), "only once")
    }

    private func lookAtADrive(_ name: String) {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch.tap()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        tap("Back")
    }

    func testTenDrivesAndSharing() {
        open("-demo", "10")
        XCTAssertTrue(text("10 drives").waitForExistence(timeout: 20))
        keep("12-your-map", after: 5)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mount Tamalpais' AND label CONTAINS '10.7 mi'")).firstMatch.exists)
        text("Mount Tamalpais").tap()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        keep("14-old-drive", after: 4)
        for part in ["Thursday, December 17", "0:38", "10.7"] { XCTAssertTrue(text(part).exists, "no \(part) on the page of the drive") }
        tap("Share")
        XCTAssertTrue(text("Picture of").waitForExistence(timeout: 30))
        keep("11-share")
        tap("Red")
        app.switches.firstMatch.switches.firstMatch.tap()
        XCTAssertTrue(text("Picture of").waitForExistence(timeout: 30))
        keep("11b-share-red-with-ends", after: 3)
        tap("Close")
        tap("Delete")
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(text("9 drives").waitForExistence(timeout: 5))
    }

    func testFromTheEleventhDriveToEveryDrive() {
        openWithoutAPlan(drives: 11, saying: "turned gray")
        keep("15-eleventh-drive", after: 5)
        // The gray one can go without paying.
        let gray = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Point Reyes' AND label CONTAINS ' mi'")).firstMatch
        for _ in 0..<8 where !(gray.exists && gray.isHittable) { app.scrollViews.firstMatch.swipeUp() }
        gray.press(forDuration: 1.2)
        tap("Delete")
        XCTAssertTrue(app.alerts.buttons["Delete"].waitForExistence(timeout: 5))
        keep("15a-delete-a-gray-drive")
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(text("10 drives").waitForExistence(timeout: 5))
        waitForGray({ $0 < 25 }, "the deleted road is off the map too")
        XCTAssertFalse(app.buttons["Subscribe for $4.99 a month"].exists, "deleting is free")
        openWithoutAPlan()
        keep("15b-more-gray", after: 4)
        app.descendants(matching: .any)["card"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '$4.99 a month' AND label CONTAINS 'Renews every month until you cancel'")).firstMatch.exists, "the price is on the sign too")
        XCTAssertTrue(text("and 9 more").exists)
        for link in ["Restore", "Terms", "Privacy"] { XCTAssertTrue(text(link).exists, "no \(link)") }
        keep("16-paid-screen")
        tap("Subscribe for $4.99 a month")
        XCTAssertTrue(text("All 21 drives are open").waitForExistence(timeout: 20))
        keep("17-every-road-green", after: 4)
        app.descendants(matching: .any)["card"].firstMatch.tap()
        XCTAssertTrue(text("All 21 drives are open").waitForNonExistence(timeout: 5), "a tap puts the card away")
        tap("Settings")
        XCTAssertTrue(text("Renews ").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Manage plan"].exists)
        keep("18b-settings-paid")
        tap("Close")
        tap("Road posters")
        XCTAssertTrue(text("Poster of December").waitForExistence(timeout: 20))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'November'")).firstMatch.tap() // "November 2026" once that year is over
        XCTAssertTrue(text("Poster of November").waitForExistence(timeout: 10))
        tap("Share poster")
        keep("19c-sending-a-poster", after: 4)
    }

    /// The plan runs out: gray again, said once, nothing lost.
    func testWhenThePlanEnds() throws {
        openWithoutAPlan()
        app.descendants(matching: .any)["card"].firstMatch.tap()
        tap("Subscribe for $4.99 a month")
        XCTAssertTrue(text("All 21 drives are open").waitForExistence(timeout: 20))
        app.descendants(matching: .any)["card"].firstMatch.tap()
        XCUIDevice.shared.press(.home)
        for sale in store.allTransactions() { try store.disableAutoRenewForTransaction(identifier: sale.identifier) }
        Thread.sleep(forTimeInterval: 3)
        app.activate()
        tap("Settings")
        XCTAssertTrue(text("Open until ").waitForExistence(timeout: 20), "cancelled, but paid until the end of the month")
        XCTAssertFalse(text("Renews ").exists)
        XCTAssertTrue(app.buttons["Manage plan"].exists)
        keep("17a-cancelled")
        tap("Close")
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 5); print("DIAG after home: state \(app.state.rawValue)"); keep("zz-after-home")
        app.activate(); Thread.sleep(forTimeInterval: 3)
        XCUIApplication(bundleIdentifier: "com.apple.Preferences").activate()
        Thread.sleep(forTimeInterval: 5); print("DIAG after another app: state \(app.state.rawValue)"); keep("zz-other-app")
        try store.expireSubscription(productIdentifier: "roadquilt.allroads.month")
        Thread.sleep(forTimeInterval: 3)
        app.activate()
        let log = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'LOG'")).firstMatch
        func say(_ s: String) { print("DIAG \(s) ended=\(text("Your plan ended").exists) store=\(store.allTransactions().map { "\($0.identifier) \(String(describing: $0.expirationDate))" })\n" + log.label.split(separator: "\n").suffix(30).map { "DIAG " + $0 }.joined(separator: "\n")) }
        say("now")
        Thread.sleep(forTimeInterval: 25); say("25 s later")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 3); app.activate()
        Thread.sleep(forTimeInterval: 10); say("second return")
        app.terminate(); open("-demo", "21"); Thread.sleep(forTimeInterval: 10); say("new launch")
        XCTAssertTrue(text("Your plan ended").waitForExistence(timeout: 20))
        XCTAssertTrue(text("21 drives").exists)
        keep("17b-plan-ended", after: 3)
        // Everything that is paid for is closed again.
        tap("Road posters")
        tap("Share poster")
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 15), "sharing a poster needs a running plan")
        tap("Not now")
        tap("Close")
        let gray = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Point Reyes' AND label CONTAINS ' mi'")).firstMatch
        for _ in 0..<8 where !(gray.exists && gray.isHittable) { app.scrollViews.firstMatch.swipeUp() }
        gray.tap()
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 15), "an older drive needs a running plan")
        tap("Not now")
        tap("Settings")
        XCTAssertTrue(text("Free opens your latest 10 drives").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Manage plan"].exists)
    }

    /// Puts a finger on a road of the map: where the most of its color is close together, and none of the other color is near.
    private func tapRoad(_ color: (Int, Int, Int), notNear other: (Int, Int, Int)) {
        let shot = XCUIScreen.main.screenshot().image, picture = shot.cgImage!, scale = CGFloat(picture.width) / shot.size.width, step = 4
        let width = picture.width / step, height = picture.height / step
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let canvas = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        canvas.interpolationQuality = .none
        canvas.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        // Between the signs on top of the map and the list under it, and on the left, because Apple's own highways on the right are gray too.
        let spots = { (color: (Int, Int, Int)) -> [(x: Int, y: Int)] in
            (height * 20 / 100 ..< height * 55 / 100).flatMap { y in (20 ..< width * 6 / 10).compactMap { x in
                let at = (y * width + x) * 4
                return abs(Int(pixels[at]) - color.0) < 10 && abs(Int(pixels[at + 1]) - color.1) < 10 && abs(Int(pixels[at + 2]) - color.2) < 10 ? (x, y) : nil
            } }
        }
        // The edges of Apple's black letters are gray too.
        let good = spots(color), bad = spots(other), letters = spots((9, 9, 9)) + spots((26, 26, 26))
        func near(_ spot: (x: Int, y: Int), _ all: [(x: Int, y: Int)], _ away: Int) -> Int { all.count { abs($0.x - spot.x) <= away && abs($0.y - spot.y) <= away } }
        let apart = Int(24 * scale) / step // 24 points
        guard let best = good.filter({ near($0, bad, apart) == 0 && near($0, letters, apart / 3) == 0 }).max(by: { near($0, good, 4) < near($1, good, 4) }) else { return XCTFail("no road of this color on the map: \(good.count), \(bad.count)") }
        app.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: CGFloat(best.x * step) / scale, dy: CGFloat(best.y * step) / scale)).tap()
    }

    /// A road on the map is a door just like its row in the list.
    func testATapOnARoad() {
        let green = (11, 122, 70), gray = (133, 139, 137)
        openWithoutAPlan()
        waitForGray({ $0 > 60 }, "gray roads")
        Thread.sleep(forTimeInterval: 2)
        tapRoad(gray, notNear: green)
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 15), "a gray road is closed")
        XCTAssertFalse(app.buttons["Rename"].exists)
        tap("Not now")
        Thread.sleep(forTimeInterval: 2)
        tapRoad(green, notNear: gray)
        XCTAssertTrue(app.buttons["Rename"].waitForExistence(timeout: 10), "a green road opens its drive")
        keep("23-opened-from-the-map")
        open("-freshStart")
        tap("Look around first")
        XCTAssertTrue(text("This is an example").waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 4)
        tapRoad(green, notNear: gray)
        XCTAssertTrue(text("Average").waitForExistence(timeout: 10), "the example opens too")
    }

    /// A parent says yes while the child still looks at the price. The app has to hear it by itself.
    func testAParentApprovesWhileTheAppIsOpen() throws {
        store.askToBuyEnabled = true
        openWithoutAPlan()
        app.descendants(matching: .any)["card"].firstMatch.tap()
        tap("Subscribe for $4.99 a month")
        XCTAssertTrue(text("waiting for approval").waitForExistence(timeout: 20))
        keep("17f-waiting-for-a-parent", after: 0)
        app.alerts.buttons["OK"].tap()
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].exists, "nothing is open yet")
        let request = try XCTUnwrap(store.allTransactions().first { $0.pendingAskToBuyConfirmation })
        try store.approveAskToBuyTransaction(identifier: request.identifier)
        XCTAssertTrue(text("All 21 drives are open").waitForExistence(timeout: 30), "the app never heard the yes")
        waitForGray({ $0 < 25 }, "every road is green")
    }

    /// The roads turn green with the plan and gray without it, every time. Apple's map sometimes kept the old lines.
    func testTheMapFollowsThePlan() throws {
        openWithoutAPlan()
        waitForGray({ $0 > 60 }, "gray before the plan")
        for round in 1...4 {
            app.descendants(matching: .any)["card"].firstMatch.tap()
            tap("Subscribe for $4.99 a month")
            XCTAssertTrue(text("All 21 drives are open").waitForExistence(timeout: 20))
            waitForGray({ $0 < 25 }, "green in round \(round)")
            keep("17e-green-\(round)", after: 0)
            app.descendants(matching: .any)["card"].firstMatch.tap()
            XCUIDevice.shared.press(.home)
            for sale in store.allTransactions() { try? store.disableAutoRenewForTransaction(identifier: sale.identifier) }
            try store.expireSubscription(productIdentifier: "roadquilt.allroads.month")
            Thread.sleep(forTimeInterval: 3)
            app.activate()
            XCTAssertTrue(text("Your plan ended").waitForExistence(timeout: 20))
            waitForGray({ $0 > 60 }, "gray again in round \(round)")
        }
    }

    /// The two Restore buttons say what they found, and a gray drive looks locked.
    func testRestoring() {
        openWithoutAPlan()
        XCTAssertTrue(text("284 miles").exists, "gray drives count too")
        XCTAssertTrue(text("21 drives").exists)
        app.descendants(matching: .any)["card"].firstMatch.tap()
        XCTAssertTrue(text("Your 11 older ones stay saved.").waitForExistence(timeout: 10))
        tap("Restore")
        XCTAssertTrue(app.alerts.staticTexts["No running plan was found for this Apple Account."].waitForExistence(timeout: 20))
        keep("16a-nothing-to-restore")
        app.alerts.buttons["OK"].tap()
        tap("Not now")
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS ' mi'")), locked = rows.matching(NSPredicate(format: "value == 'Saved. Opens with your older drives'"))
        XCTAssertEqual(rows.firstMatch.value as? String ?? "", "", "the newest drive is open")
        for _ in 0..<8 where !(locked.firstMatch.exists && locked.firstMatch.isHittable) { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(locked.firstMatch.exists)
        keep("16b-gray-rows")
        tap("Settings")
        tap("Restore purchase")
        XCTAssertTrue(app.alerts.staticTexts["No running plan was found for this Apple Account."].waitForExistence(timeout: 20))
        app.alerts.buttons["OK"].tap()
        // The line about the plan leads to the price, because there is nothing to manage.
        text("Free opens your latest 10 drives").tap()
        tap("Subscribe for $4.99 a month")
        XCTAssertTrue(text("Renews ").waitForExistence(timeout: 20))
        tap("Restore purchase")
        XCTAssertTrue(app.alerts.staticTexts["Your plan is running. Your older drives are open."].waitForExistence(timeout: 20))
        keep("18c-restored")
        app.alerts.buttons["OK"].tap()
        let delete = app.buttons["Delete everything"].firstMatch
        for _ in 0..<4 where !delete.isHittable { app.swipeUp() }
        delete.tap()
        XCTAssertTrue(text("This doesn’t cancel your plan.").waitForExistence(timeout: 5))
    }

    /// The last paid day passes while the app stays open the whole time. The month is thirty seconds long here.
    func testThePlanEndsWhileTheAppIsOpen() throws {
        store.timeRate = .oneRenewalEveryThirtySeconds
        openWithoutAPlan()
        app.descendants(matching: .any)["card"].firstMatch.tap()
        tap("Subscribe for $4.99 a month")
        XCTAssertTrue(text("All 21 drives are open").waitForExistence(timeout: 20))
        for sale in store.allTransactions() { try store.disableAutoRenewForTransaction(identifier: sale.identifier) }
        app.descendants(matching: .any)["card"].firstMatch.tap()
        XCTAssertTrue(text("Your plan ended").waitForExistence(timeout: 150), "older drives stayed open after the last paid day")
        waitForGray({ $0 > 60 }, "gray again")
        keep("17e-ended-while-open")
    }

    /// The card is refused when the month is over. The way out is Apple's own page, never a second purchase.
    func testARefusedCard() throws {
        openWithoutAPlan()
        app.descendants(matching: .any)["card"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 20))
        store.billingGracePeriodIsEnabled = false
        store.shouldEnterBillingRetryOnRenewal = true
        tap("Subscribe for $4.99 a month")
        XCTAssertTrue(text("All 21 drives are open").waitForExistence(timeout: 20))
        app.descendants(matching: .any)["card"].firstMatch.tap()
        let refused = text("so older drives are gray. Tap to fix it.")
        XCUIDevice.shared.press(.home)
        try store.forceRenewalOfSubscription(productIdentifier: "roadquilt.allroads.month")
        Thread.sleep(forTimeInterval: 3)
        app.activate()
        XCTAssertTrue(refused.waitForExistence(timeout: 20))
        waitForGray({ $0 > 60 }, "gray until it is fixed")
        keep("17c-card-refused")
        tap("Settings")
        XCTAssertTrue(text("Your payment didn’t go through. Tap to fix it.").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Manage plan"].exists)
        tap("Close")
        let gray = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Point Reyes' AND label CONTAINS ' mi'")).firstMatch
        for _ in 0..<8 where !(gray.exists && gray.isHittable) { app.scrollViews.firstMatch.swipeUp() }
        gray.tap()
        keep("17d-manage-at-apple", after: 15)
        XCTAssertFalse(app.buttons["Subscribe for $4.99 a month"].exists, "they have a plan already")
        XCTAssertFalse(app.buttons["Rename"].exists, "and the drive stays closed")
        XCTAssertGreaterThan(share(of: (242, 242, 247), in: XCUIScreen.main.screenshot()), 3000, "Apple's gray page lies over the map")
        open("-demo", "21")
        XCTAssertTrue(refused.waitForExistence(timeout: 20))
        app.descendants(matching: .any)["card"].firstMatch.tap()
        keep("17d-manage-from-the-card", after: 10)
        XCTAssertGreaterThan(share(of: (242, 242, 247), in: XCUIScreen.main.screenshot()), 3000, "and over it from the card too")
        open("-demo", "21")
        XCTAssertTrue(refused.waitForExistence(timeout: 20))
        tap("Settings")
        tap("Manage plan")
        keep("17d-manage-from-settings", after: 10)
        XCTAssertFalse(app.buttons["Subscribe for $4.99 a month"].exists, "Apple's page opens, not the price")
        XCTAssertGreaterThan(share(of: (242, 242, 247), in: XCUIScreen.main.screenshot()), 3000, "Apple's gray page lies over Settings")
        // When Apple's page doesn't come, a second press opens it in the browser.
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        safari.terminate()
        open("-demo", "21", "-noPlanPage")
        XCTAssertTrue(refused.waitForExistence(timeout: 20))
        let card = app.descendants(matching: .any)["card"].firstMatch
        card.tap()
        XCTAssertFalse(safari.wait(for: .runningForeground, timeout: 4), "Apple gets a moment first")
        card.tap()
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20), "from the card")
        keep("17d-manage-in-the-browser", after: 5)
        safari.terminate()
        app.activate()
        tap("Settings")
        tap("Manage plan")
        XCTAssertFalse(safari.wait(for: .runningForeground, timeout: 4), "Apple gets a moment first")
        tap("Manage plan")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20), "from Settings")
    }

    /// The person's own roads as a poster. Looking is free, sharing is part of the plan.
    func testRoadPosters() {
        openWithoutAPlan()
        tap("Road posters")
        XCTAssertTrue(text("Poster of December, Night drive").waitForExistence(timeout: 20))
        keep("19-road-posters")
        tap("Highway sign")
        XCTAssertTrue(text("Poster of December, Highway sign").waitForExistence(timeout: 10))
        keep("19b-another-style")
        tap("Share poster")
        XCTAssertTrue(app.buttons["Subscribe for $4.99 a month"].waitForExistence(timeout: 15))
    }

    /// Someone at a desk, like Apple's reviewer, sees a finished drive, the sign, the posters and the plan without driving. Nothing asks for location.
    func testLookingAroundWithoutDriving() {
        app.resetAuthorizationStatus(for: .location)
        open("-freshStart")
        tap("Look around first")
        XCTAssertTrue(text("This is an example").waitForExistence(timeout: 10))
        keep("21-looking-around", after: 3)
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Highway 1 loop'")).firstMatch.tap()
        XCTAssertTrue(text("Average").waitForExistence(timeout: 5))
        keep("21b-example-drive", after: 3)
        tap("Back")
        tap("Your road sign")
        XCTAssertTrue(text("Stinson Beach, ").waitForExistence(timeout: 10))
        tap("Close")
        tap("Road posters")
        XCTAssertTrue(text("Poster of").waitForExistence(timeout: 20))
        keep("21c-example-poster")
        tap("Share poster")
        tap("Subscribe for $4.99 a month")
        XCTAssertTrue(app.buttons["Share poster"].waitForExistence(timeout: 20))
        tap("Close")
        XCTAssertTrue(text("Your plan is running.").waitForExistence(timeout: 10))
        keep("21d-plan-without-drives")
    }

    /// The places of the person's own drives. Free to look at and to share.
    func testTheRoadSign() {
        open("-demo", "21")
        tap("Your road sign")
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 15))
        XCTAssertTrue(text("Point Reyes, ").waitForExistence(timeout: 5))
        keep("20-road-sign")
        tap("Share")
        keep("20b-sending-the-road-sign", after: 4)
    }

    func testSettings() {
        open("-demo", "21")
        tap("Settings")
        XCTAssertTrue(text("Export all drives, free").waitForExistence(timeout: 10))
        keep("18-settings")
        XCTAssertTrue(text("Help and contact").exists)
        tap("Start with your car")
        XCTAssertTrue(text("Automation").waitForExistence(timeout: 5))
        keep("18d-start-with-your-car")
        tap("Got it")
        tap("Privacy and terms")
        keep("18c-privacy")
        tap("Close")
        tap("Delete everything")
        app.alerts.buttons["Delete everything"].tap()
        XCTAssertTrue(text("No account").waitForExistence(timeout: 5))
    }
}

import CoreLocation
import StoreKitTest
import XCTest

/// Every screen in Arabic, from right to left: also the ones the other languages only show in LanguageTests by their main state.
/// "Miles" are for the first walk, kilometers for the rest, and both ways of writing numbers (٠١٢ in Saudi Arabia, 012 in the Emirates).
final class ArabicTests: TranslatedCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        try use("ar", "ar_SA")
    }

    func testTheWalk() {
        walk()
    }

    func testTheWalkInTheEmirates() throws {
        try use("ar", "ar_AE")
        walk()
    }

    /// Things that start on the left in English start on the right here.
    func testItReadsFromTheRight() {
        open("-demo", "10")
        see("Start a drive")
        let middle = app.frame.midX
        XCTAssertLessThan(app.buttons[say("Settings")].frame.midX, middle)
        lookAt("Mount Tamalpais")
        XCTAssertGreaterThan(app.buttons[say("Back")].firstMatch.frame.midX, middle)
        press("Back")
        press("Not now") // the price page opens once after the first finished drive
        press("Road posters")
        see("Share poster")
        XCTAssertGreaterThan(app.buttons[say("Night drive")].firstMatch.frame.midX, app.buttons[say("Highway sign")].firstMatch.frame.midX, "the first style is on the right")
    }

    private func move(_ range: ClosedRange<Int>) {
        for step in range {
            let share = Double(step) / 60
            let spot = CLLocationCoordinate2D(latitude: 37.8078 + 0.0262 * share, longitude: -122.4750 - 0.0050 * share)
            XCUIDevice.shared.location = XCUILocation(location: CLLocation(coordinate: spot, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5, course: 350, speed: 28, timestamp: Date()))
            Thread.sleep(forTimeInterval: 1)
        }
    }

    func testARealDrive() {
        app.resetAuthorizationStatus(for: .location)
        move(0...0)
        open("-freshStart", "-inKilometers")
        press("Start a drive")
        press("Continue")
        answerApple("Allow While")
        see("End drive")
        picture("21-just-started")
        press("End drive")
        see("Stop without saving")
        picture("22-nothing-to-save")
        press("Keep recording")
        move(1...20)
        picture("23-recording")
        XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
        move(21...26)
        XCUIDevice.shared.press(.home)
        picture("24-lock-screen", isAppleOnTop: true)
        phone.swipeUp()
        XCUIDevice.shared.press(.home)
        picture("25-island", isAppleOnTop: true)
        app.activate()
        press("End drive")
        see("End and save")
        picture("26-end-this-drive")
        press("End and save")
        see("Share this drive")
        Thread.sleep(forTimeInterval: 4)
        picture("27-saved")
        press("Rename")
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5))
        picture("28-rename")
        press("Cancel")
        press("Done")
        see("1 drive")
        picture("29-first-drive")
        done()
    }

    func testSayingNoToLocation() {
        app.resetAuthorizationStatus(for: .location)
        open("-freshStart", "-inKilometers")
        press("Start a drive")
        press("Continue")
        answerApple("Don")
        see("Open Settings")
        picture("31-location-off")
        press("Look around first")
        see("This is an example. Your own drives will show here.")
        picture("32-look-around")
        lookAt("Highway 1 loop")
        see("Average %@")
        picture("33-example-drive")
        press("Back")
        press("Your road sign")
        picture("34-example-sign")
        press("Close")
        press("Road posters")
        see("Share poster")
        picture("35-example-poster")
        done()
    }

    func testSmallerThings() {
        open("-freshStart", "-cutOff")
        see("Looks right")
        picture("41-cut-off")
        open("-demo", "11", "-inKilometers")
        see("%@ turned gray. It’s saved, but free opens your latest\u{a0}10.")
        picture("42-eleventh-drive")
        app.descendants(matching: .any)["card"].firstMatch.tap()
        see("Your older drive")
        picture("43-pay-for-one")
        press("Not now")
        press("Road posters")
        press("Highway sign")
        picture("44-poster-highway-sign")
        press("Close")
        press("Settings")
        see("Distance")
        picture("45-settings-kilometers")
        press("Delete everything")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        picture("46-delete-everything")
        app.alerts.buttons[say("Keep them")].tap()
        press("Close")
        lookAt("Mount Tamalpais")
        see("Rename")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "ديسمبر")).firstMatch.exists, "the day is in another calendar than the posters")
        picture("47-a-drive-in-kilometers")
        press("Rename")
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5))
        app.textFields.firstMatch.typeText(" طريق الساحل")
        picture("48-arabic-name")
        press("Save")
        picture("49-both-ways-of-writing")
        press("Share")
        see("Share picture")
        picture("50-share-in-kilometers")
        press("Share")
        Thread.sleep(forTimeInterval: 3)
        picture("51-sending", isAppleOnTop: true)
        open("-demo", "2")
        see("%lld drives", count: 2)
        picture("52-two-drives")
        lookAt("Mount Tamalpais")
        press("Delete")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        picture("53-delete-a-drive")
        app.alerts.buttons[say("Delete")].tap()
        see("1 drive")
        done()
    }

    /// Paying and the end of the plan. The pretend store answers on iOS 26 only.
    func testThePlan() throws {
        open("-demo", "21")
        app.descendants(matching: .any)["card"].firstMatch.tap()
        see("Subscribe for %@ a month")
        picture("61-pay")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", say("Subscribe for %@ a month"))).firstMatch.tap()
        see("All %lld drives are open", count: 21)
        picture("62-everything-open")
        press("Settings")
        see("Renews %@")
        picture("63-settings-with-a-plan")
        press("Close")
        press("Road posters")
        press("Share poster")
        Thread.sleep(forTimeInterval: 4)
        picture("64-poster-sending", isAppleOnTop: true)
        open("-demo", "21")
        see("Start a drive")
        XCUIDevice.shared.press(.home)
        for sale in store.allTransactions() { try store.disableAutoRenewForTransaction(identifier: sale.identifier) }
        try store.expireSubscription(productIdentifier: "roadquilt.allroads.month")
        Thread.sleep(forTimeInterval: 3)
        app.activate()
        see("Start a drive")
        picture("65-after-the-plan")
        done()
    }

    func testTheLargestLetters() {
        let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        open("-freshStart", largest[0], largest[1])
        see("Start a drive")
        picture("71-large-first-open")
        open("-freshStart", "-parked", largest[0], largest[1])
        see("Keep going")
        picture("72-large-saved")
        open("-demo", "21", largest[0], largest[1])
        see("%lld older drives are gray. They’re saved, but free opens your latest 10.")
        picture("73-large-map")
        checkTheTop()
        app.descendants(matching: .any)["card"].firstMatch.tap()
        see("Subscribe for %@ a month")
        picture("74-large-pay")
        press("Not now")
        press("Your road sign")
        picture("75-large-sign")
        press("Close")
        press("Road posters")
        see("Share poster")
        picture("76-large-posters")
        press("Close")
        press("Settings")
        picture("77-large-settings")
        press("Start with your car")
        picture("78-large-car")
        press("Got it")
        press("Privacy and terms")
        picture("79-large-privacy")
        done()
    }

    /// Arabic counts in six ways.
    func testTheWaysOfCounting() {
        for (count, words) in [(0, "لا رحلات"), (1, "رحلة واحدة"), (2, "رحلتان"), (3, "رحلات"), (11, "رحلة"), (100, "رحلة")] {
            XCTAssertEqual(say("%lld drives", count: count), words)
        }
        XCTAssertEqual(say("%lld minutes", count: 5), "دقائق")
        XCTAssertEqual(say("%lld hours", count: 2), "ساعتان")
    }
}

import CoreLocation
import StoreKitTest
import XCTest

/// What the tests of the translated app share. Only for the project made from translated.yml. Without the languages they skip.
class TranslatedCase: XCTestCase {
    let app = XCUIApplication()
    let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    var store: SKTestSession!
    private(set) var language = "", locale = ""
    var problems: [String] = []
    private var words: Bundle!
    /// Apple's check calls some Arabic lines cut off that are whole in the pictures: the letters reach higher and lower than the road font's.
    /// The same goes for distances, which start with an invisible mark (U+200F) that the check counts as a letter.
    /// These screens were looked at one by one on both phones, December 26. Look again when their layout changes.
    private let wholeInArabic: Set = ["22-nothing-to-save", "26-end-this-drive", "27-saved", "28-rename", "29-first-drive", "48-arabic-name", "63-settings-with-a-plan"]
    /// Every English text as a pattern, to find one that should have been translated.
    private var english: [NSRegularExpression] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
        store = try SKTestSession(configurationFileNamed: "Roadquilt")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
    }

    func use(_ language: String, _ locale: String) throws {
        guard let path = Bundle(for: Self.self).path(forResource: language, ofType: "lproj") else { throw XCTSkip("Made without translated.yml") }
        (self.language, self.locale) = (language, locale)
        words = Bundle(path: path)
        let keys = ["strings", "stringsdict"].flatMap { kind -> [String] in
            let table = words.url(forResource: "Localizable", withExtension: kind).flatMap { NSDictionary(contentsOf: $0) } as? [String: Any]
            return table.map { Array($0.keys) } ?? []
        }
        XCTAssertGreaterThan(keys.count, 190)
        english = try keys.filter { key in
            let own = key.replacingOccurrences(of: "%@", with: "").replacingOccurrences(of: "%lld", with: "").trimmingCharacters(in: .whitespaces)
            // "Name" is also a German word. And the names of drives stay as they were saved.
            return own.count > 3 && !["loop", "Around", "hours and minutes"].contains(own) && words.localizedString(forKey: key, value: nil, table: nil) != key
        }.map { key in
            try NSRegularExpression(pattern: "^" + NSRegularExpression.escapedPattern(for: key).replacingOccurrences(of: "%@", with: ".+").replacingOccurrences(of: "%lld", with: ".+") + "$")
        }
    }

    /// The translation of an English text. With a blank in it, the longest piece beside the blank, because what goes in isn't known here.
    /// For a counted text, the form that belongs to `count`.
    func say(_ english: String, count: Int = 11) -> String {
        var text = words.localizedString(forKey: english, value: nil, table: nil)
        XCTAssertNotEqual(text, english, "\(language) has no \(english)")
        if english.contains("%lld"), !english.contains("%@") {
            let place = Locale(identifier: locale)
            text = String(format: text, locale: place, count)
            for number in [String(count), count.formatted(.number.locale(place))] { text = text.replacingOccurrences(of: number, with: "%") }
        }
        return text.replacingOccurrences(of: "%([0-9]\\$)?(@|lld)", with: "%", options: .regularExpression)
            .components(separatedBy: "%").max { $0.count < $1.count }!.trimmingCharacters(in: .whitespaces)
    }

    func open(_ arguments: String...) {
        app.launchArguments = arguments + ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
    }

    func see(_ english: String, count: Int = 11) {
        let part = say(english, count: count)
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 20), "never saw \(part)")
    }

    func press(_ english: String) {
        let name = say(english)
        XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 15), "no \(name) button")
        (app.buttons.matching(identifier: name).allElementsBoundByIndex.last { $0.isHittable } ?? app.buttons[name].firstMatch).tap()
    }

    /// Opens a drive by its name. Names are the same in every language.
    func lookAt(_ drive: String) {
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", drive)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20), "no \(drive)")
        row.tap()
    }

    /// Apple's question about location, with an English name because the simulator itself is in English.
    func answerApple(_ start: String) {
        var answer = phone.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
        if !answer.waitForExistence(timeout: 10) {
            // An iPhone set to another language asks in it. The last two answers are "While using" and "Don't allow".
            let answers = phone.alerts.firstMatch.buttons
            XCTAssertGreaterThan(answers.count, 2, "Apple didn't ask")
            answer = phone.alerts.buttons[answers.element(boundBy: answers.count - (start == "Don" ? 1 : 2)).label].firstMatch
        }
        answer.tap()
        XCTAssertTrue(answer.waitForNonExistence(timeout: 10), "Apple's question is still there")
    }

    func picture(_ name: String, isAppleOnTop: Bool = false) {
        Thread.sleep(forTimeInterval: 2)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "screen-\(language)-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        guard !isAppleOnTop else { return } // the checks can't reach the app behind it
        do {
            look(try app.snapshot(), name, app.frame)
            try app.performAccessibilityAudit(for: .textClipped) { issue in
                if let element = issue.element, element.elementType != .map, !(self.language == "ar" && (self.wholeInArabic.contains(name) || element.label.hasPrefix("\u{200f}"))) { self.problems.append("\(name): [\(element.label)] \(element.frame)") }
                return true
            }
        } catch {
            problems.append("\(name): not checked, \(error.localizedDescription)") // go on, so one run shows every screen
        }
    }

    /// Texts still in English, and texts that stick out at the side. Apple's map has its own.
    private func look(_ element: XCUIElementSnapshot, _ screen: String, _ whole: CGRect) {
        if element.elementType == .map { return }
        let label = element.label, all = NSRange(label.startIndex..., in: label)
        if english.contains(where: { $0.firstMatch(in: label, range: all) != nil }) { problems.append("\(screen): in English [\(label)]") }
        if element.elementType == .staticText, whole.intersects(element.frame), element.frame.minX < -1 || element.frame.maxX > whole.maxX + 1, !screen.contains("poster") {
            problems.append("\(screen): sticks out [\(label)] \(element.frame)")
        }
        element.children.forEach { look($0, screen, whole) }
    }

    /// The sign and the buttons at the top of the map share one row, whatever the words are.
    func checkTheTop() {
        let sign = app.descendants(matching: .any)["total"].firstMatch.frame, button = app.buttons[say("Settings")].firstMatch.frame
        if sign.insetBy(dx: -4, dy: 0).intersects(button) || button.minX < 10 || button.maxX > app.frame.maxX - 10 { problems.append("top of the map: \(sign) \(button)") }
    }

    func done() {
        XCTAssertTrue(problems.isEmpty, "\(problems.count) problems:\n" + problems.joined(separator: "\n"))
    }

    /// Everything a person comes by, from the first opening to sharing a drive.
    func walk() {
        app.resetAuthorizationStatus(for: .location)
        open("-freshStart")
        see("Start a drive")
        picture("01-first-open")
        press("Start a drive")
        see("Continue")
        picture("02-why-location")
        press("Continue")
        picture("03-allow-location", isAppleOnTop: true)
        // Apple's question stays on top even when the app opens again, so it needs an answer. Then the choice is cleared.
        answerApple("Don")
        app.resetAuthorizationStatus(for: .location)

        open("-freshStart", "-parked")
        see("Keep going")
        picture("04-saved-for-you")
        open("-demo", "21")
        see("%lld older drives are gray. They’re saved, but free opens your latest 10.")
        picture("05-map")
        checkTheTop()
        app.descendants(matching: .any)["card"].firstMatch.tap()
        see("Subscribe for %@ a month")
        picture("06-pay")
        press("Not now")
        press("Your road sign")
        see("The farthest places you drove to, and how far each one is from where you set off.")
        picture("06b-road-sign")
        press("Close")
        press("Road posters")
        see("Share poster")
        picture("07-posters")
        press("Close")
        press("Settings")
        see("Export all drives, free")
        picture("08-settings")
        press("Add the Lock Screen button")
        see("Got it")
        picture("09-lock-screen-tip")
        press("Got it")
        press("Start with your car")
        see("Got it")
        picture("09b-car-tip")
        press("Got it")
        press("Privacy and terms")
        see("There are no ads and no trackers.")
        picture("10-privacy")
        open("-demo", "10")
        lookAt("Mount Tamalpais")
        see("Rename")
        picture("11-a-drive")
        press("Share")
        see("Share picture")
        picture("12-share")
        done()
    }
}

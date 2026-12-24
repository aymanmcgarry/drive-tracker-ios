import StoreKitTest
import XCTest

/// Goes through the screens in each language, finds everything by its translated name, and lets Apple's check look for cut off texts.
/// Only for the project made from translated.yml. Without the languages it skips.
final class LanguageTests: XCTestCase {
    private let app = XCUIApplication()
    private var words: Bundle!
    private var language = ""
    private var problems: [String] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
        let store = try SKTestSession(configurationFileNamed: "Roadquilt")
        store.resetToDefaultState()
        store.clearTransactions()
    }

    func testSpanish() throws { try walk("es-419", "es_MX") }
    func testPortuguese() throws { try walk("pt-BR", "pt_BR") }
    func testJapanese() throws { try walk("ja", "ja_JP") }
    func testGerman() throws { try walk("de", "de_DE") }
    func testFrench() throws { try walk("fr", "fr_FR") }
    func testSpanishInSpain() throws { try walk("es", "es_ES") }
    func testItalian() throws { try walk("it", "it_IT") }
    func testKorean() throws { try walk("ko", "ko_KR") }
    func testChinese() throws { try walk("zh-Hant", "zh_TW") }

    /// The translation of an English text. With a blank in it, the longest piece beside the blank, because what goes in isn't known here.
    private func say(_ english: String) -> String {
        let text = words.localizedString(forKey: english, value: nil, table: nil)
        XCTAssertNotEqual(text, english, "\(language) has no \(english)")
        return text.replacingOccurrences(of: "%([0-9]\\$)?(@|lld)", with: "%", options: .regularExpression)
            .components(separatedBy: "%").max { $0.count < $1.count }!.trimmingCharacters(in: .whitespaces)
    }

    private func open(_ locale: String, _ arguments: String...) {
        app.launchArguments = arguments + ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
    }

    private func see(_ english: String) {
        let part = say(english)
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 20), "never saw \(part)")
    }

    private func press(_ english: String) {
        let name = say(english)
        XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 15), "no \(name) button")
        (app.buttons.matching(identifier: name).allElementsBoundByIndex.last { $0.isHittable } ?? app.buttons[name].firstMatch).tap()
    }

    private func picture(_ name: String, isAppleAsking: Bool = false) {
        Thread.sleep(forTimeInterval: 2)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "screen-\(language)-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
        guard !isAppleAsking else { return } // the check can't reach the app behind Apple's question
        do {
            try app.performAccessibilityAudit(for: .textClipped) { issue in
                if let element = issue.element, element.elementType != .map { self.problems.append("\(name): [\(element.label)] \(element.frame)") }
                return true
            }
        } catch {
            problems.append("\(name): not checked, \(error.localizedDescription)") // go on, so one run shows every screen
        }
    }

    private func walk(_ language: String, _ locale: String) throws {
        guard let path = Bundle(for: Self.self).path(forResource: language, ofType: "lproj") else { throw XCTSkip("Made without translated.yml") }
        self.language = language
        words = Bundle(path: path)

        app.resetAuthorizationStatus(for: .location)
        open(locale, "-freshStart")
        see("Start a drive")
        picture("01-first-open")
        press("Start a drive")
        see("Continue")
        picture("02-why-location")
        press("Continue")
        picture("03-allow-location", isAppleAsking: true)
        // Apple's question stays on top even when the app opens again, so it needs an answer. Then the choice is cleared.
        let no = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons.matching(NSPredicate(format: "label BEGINSWITH 'Don'")).firstMatch
        XCTAssertTrue(no.waitForExistence(timeout: 10), "Apple didn't ask")
        no.tap()
        XCTAssertTrue(no.waitForNonExistence(timeout: 10), "Apple's question is still there")
        app.resetAuthorizationStatus(for: .location)

        open(locale, "-freshStart", "-parked")
        see("Keep going")
        picture("04-saved-for-you")
        open(locale, "-demo", "21")
        see("%lld older drives are gray. They’re saved, but free opens your latest 10.")
        picture("05-map")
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
        open(locale, "-demo", "10")
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Mount Tamalpais'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        row.tap()
        see("Rename")
        picture("11-a-drive")
        press("Share")
        see("Share picture")
        picture("12-share")
        XCTAssertTrue(problems.isEmpty, "cut off or not checked:\n" + problems.joined(separator: "\n"))
    }
}

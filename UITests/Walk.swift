import StoreKitTest
import Vision
import XCTest

/// What the walks through the app share.
class Walk: XCTestCase {
    var app: XCUIApplication!
    var store: SKTestSession!
    let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    /// Like "iPhone SE (3rd generation)".
    let model = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? ""

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.terminate() // an app still open from the test before this one can hold on to what that one bought
        store = try SKTestSession(configurationFileNamed: "Roadquilt")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
    }

    override func tearDownWithError() throws {
        if testRun?.failureCount ?? 0 > 0 { keep("failed", after: 0) }
    }

    func open(_ arguments: String...) {
        app.launchArguments = arguments
        app.launch()
    }

    /// Apple's pretend store can hand the plan of the test before this one to the first launch, although it was cleared.
    func openWithoutAPlan(drives: Int = 21, saying words: String = "11 older drives") {
        open("-demo", "\(drives)")
        if text(words).waitForExistence(timeout: 20) { return }
        store.clearTransactions()
        open("-demo", "\(drives)")
        XCTAssertTrue(text(words).waitForExistence(timeout: 20))
    }

    /// Leaves the app. The Home button does nothing on the simulated iPhone Duo, so there another app comes to the front.
    func leave() {
        guard model.contains("Duo") else { return XCUIDevice.shared.press(.home) }
        // Read from the screen, because `app.state` goes on saying "in front".
        XCUIApplication(bundleIdentifier: "com.apple.Preferences").activate()
        waitToRead("Apple's Settings in front") { $0.contains { $0.words.contains("Accessibility") } }
        Thread.sleep(forTimeInterval: 6) // the app hears of it some seconds later
    }

    func keep(_ name: String, after wait: TimeInterval = 1.5) {
        Thread.sleep(forTimeInterval: wait)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "screen-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func tap(_ name: String) {
        XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 20), "no \(name) button")
        // A sheet can cover a button with the same name, so take the one that can be touched.
        let buttons = app.buttons.matching(identifier: name).allElementsBoundByIndex
        (buttons.last { $0.isHittable } ?? app.buttons[name].firstMatch).tap()
    }

    func text(_ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    /// How much of the map has the gray of closed roads, in ten thousandths. The highways on Apple's map come to about 5, eleven gray drives to 140.
    func grayOnTheMap() -> Double { share(of: (133, 139, 137), in: XCUIScreen.main.screenshot(), top: 0.6) }

    /// How much of a picture has a color, in ten thousandths. Only its upper part, if you like.
    func share(of color: (Int, Int, Int), in screen: XCUIScreenshot, top: Double = 1) -> Double {
        share(of: color, in: screen.image.cgImage!, top: top)
    }

    func share(of color: (Int, Int, Int), in shot: CGImage, top: Double = 1) -> Double {
        let width = shot.width, height = Int(Double(shot.height) * top)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let canvas = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        canvas.draw(shot, in: CGRect(x: 0, y: height - shot.height, width: width, height: shot.height))
        func isNear(_ index: Int, _ value: Int) -> Bool { abs(Int(pixels[index]) - value) < 8 }
        let same = stride(from: 0, to: pixels.count, by: 4).count(where: { isNear($0, color.0) && isNear($0 + 1, color.1) && isNear($0 + 2, color.2) })
        return Double(same) / Double(width * height) * 10_000
    }

    /// The words that can be read on the screen, each with its place from 0 to 1, counted from the top left. For what Apple draws for us, like the Lock Screen card.
    func read(_ screen: XCUIScreenshot = XCUIScreen.main.screenshot()) -> [(words: String, place: CGRect)] {
        let reading = VNRecognizeTextRequest()
        reading.usesLanguageCorrection = false
        reading.minimumTextHeight = 0.008
        try? VNImageRequestHandler(cgImage: screen.image.cgImage!).perform([reading])
        return (reading.results ?? []).compactMap { found in
            let box = found.boundingBox
            return found.topCandidates(1).first.map { ($0.string, CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height)) }
        }
    }

    /// Waits until the screen reads right, and says what it read if it never does.
    func waitToRead(_ message: String, seconds: TimeInterval = 20, line: UInt = #line, _ isRight: ([(words: String, place: CGRect)]) -> Bool) {
        let limit = Date.now + seconds
        var seen = read()
        while !isRight(seen), Date.now < limit {
            Thread.sleep(forTimeInterval: 1)
            seen = read()
        }
        XCTAssertTrue(isRight(seen), "\(message): \(seen.map(\.words))", line: line)
    }

    func waitForGray(_ isRight: (Double) -> Bool, _ message: String) {
        let limit = Date.now + 15
        while !isRight(grayOnTheMap()), Date.now < limit { Thread.sleep(forTimeInterval: 1) }
        let gray = grayOnTheMap()
        XCTAssertTrue(isRight(gray), "\(message): \(gray)")
    }
}

import CoreLocation
import XCTest

final class ProbeUITests: XCTestCase {
    private let app = XCUIApplication(), phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    private func probe(_ name: String, _ extra: String..., moves: Bool = true) {
        continueAfterFailure = false
        app.resetAuthorizationStatus(for: .location)
        app.launchArguments = ["-freshStart", "-probe"] + extra
        app.launch()
        for button in ["Start a drive", "Continue"] {
            XCTAssertTrue(app.buttons[button].firstMatch.waitForExistence(timeout: 20))
            app.buttons[button].firstMatch.tap()
        }
        XCTAssertTrue(phone.buttons["Allow While Using App"].waitForExistence(timeout: 10))
        phone.buttons["Allow While Using App"].tap()
        XCTAssertTrue(app.buttons["End drive"].waitForExistence(timeout: 10))
        for part in 0..<3 {
            for step in 0..<6 {
                if moves {
                    let spot = CLLocationCoordinate2D(latitude: 37.8078 + 0.0005 * Double(part * 6 + step), longitude: -122.4750)
                    XCUIDevice.shared.location = XCUILocation(location: CLLocation(coordinate: spot, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5, course: 0, speed: 28, timestamp: Date()))
                }
                Thread.sleep(forTimeInterval: 1.5)
            }
            print("PROBE-RESULT", name, part, app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'PROBE'")).firstMatch.label)
        }
    }
    func testAPlain() { probe("beside a plain one", "-plain") }
    func testBSimple() { probe("simple settings", "-simple") }
    func testCLive() { probe("live updates", "-live") }
    func testDRoute() { probe("simctl route", "-plain", moves: false) }
}

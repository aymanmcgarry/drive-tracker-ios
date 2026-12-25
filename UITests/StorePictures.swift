import CoreLocation
import StoreKitTest
import XCTest

/// Takes the screens for the App Store pictures. `design/store-pictures/make.js` puts the captions on them.
final class StorePictures: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        let store = try SKTestSession(configurationFileNamed: "Roadquilt")
        store.resetToDefaultState()
        store.clearTransactions()
    }

    private func open(_ arguments: [String]) {
        app.launchArguments = arguments
        app.launch()
    }

    private func tap(_ name: String) {
        XCTAssertTrue(app.buttons[name].firstMatch.waitForExistence(timeout: 15), "no \(name) button")
        (app.buttons.matching(identifier: name).allElementsBoundByIndex.last { $0.isHittable } ?? app.buttons[name].firstMatch).tap()
    }

    private func see(_ part: String) {
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch.waitForExistence(timeout: 20), "never saw \(part)")
    }

    private func keep(_ name: String) {
        Thread.sleep(forTimeInterval: 5)
        let shot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        shot.name = "store-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testMiles() { ownDrives("mi") }
    func testKilometers() { ownDrives("km", "-inKilometers") }

    private func ownDrives(_ unit: String, _ extra: String...) {
        open(["-demo", "10"] + extra)
        see("10 drives")
        app.descendants(matching: .any)["card"].firstMatch.tap()
        tap("Got it")
        XCTAssertTrue(app.buttons["Start a drive"].waitForExistence(timeout: 5))
        keep("1-map-\(unit)")
        tap("Your road sign")
        see("The farthest places")
        keep("3-sign-\(unit)")
        tap("Close")
        tap("Road posters")
        see("Poster of")
        tap("Highway sign")
        keep("6-poster-\(unit)")
        tap("Close")
        tap("Settings")
        tap("Privacy and terms")
        see("There are no ads")
        keep("4-privacy-\(unit)")
        open(["-demo", "10"] + extra)
        see("Mount Tamalpais")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Highway 1 loop'")).firstMatch.tap()
        see("Average")
        keep("5b-drive-\(unit)")
        tap("Share")
        see("Picture of")
        keep("5-share-\(unit)")
    }

    /// The picture App Store Connect asks for with the plan. No caption goes on it.
    func testPricePage() {
        open(["-demo", "21"])
        see("11 older drives")
        app.descendants(matching: .any)["card"].firstMatch.tap()
        see("Subscribe for $4.99 a month")
        keep("7-price")
    }

    /// Along Highway 1 by Muir Beach, one reading a second.
    func testOnTheWayInMiles() { onTheWay("mi") }
    func testOnTheWayInKilometers() { onTheWay("km", "-inKilometers") }

    private func onTheWay(_ unit: String, _ extra: String...) {
        app.resetAuthorizationStatus(for: .location)
        go(Self.road[0])
        open(["-freshStart"] + extra)
        tap("Start a drive")
        tap("Continue")
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow While Using App"]
        XCTAssertTrue(allow.waitForExistence(timeout: 10))
        allow.tap()
        for spot in Self.road {
            go(spot)
            Thread.sleep(forTimeInterval: 1)
        }
        keep("2-recording-\(unit)")
    }

    private func go(_ spot: (Double, Double)) {
        let place = CLLocationCoordinate2D(latitude: spot.0, longitude: spot.1)
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(coordinate: place, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5, course: 300, speed: 28, timestamp: Date()))
    }

    /// Road data © OpenStreetMap contributors.
    private static let road: [(Double, Double)] = [
        (37.86380, -122.57508), (37.86405, -122.57494), (37.86429, -122.57479), (37.86453, -122.57464), (37.86477, -122.57455), (37.86498, -122.57476),
        (37.86520, -122.57497), (37.86541, -122.57518), (37.86562, -122.57539), (37.86584, -122.57560), (37.86605, -122.57581), (37.86626, -122.57601),
        (37.86644, -122.57626), (37.86659, -122.57654), (37.86675, -122.57682), (37.86690, -122.57711), (37.86696, -122.57738), (37.86677, -122.57763),
        (37.86659, -122.57787), (37.86640, -122.57812), (37.86622, -122.57837), (37.86600, -122.57827), (37.86577, -122.57809), (37.86555, -122.57790),
        (37.86532, -122.57772), (37.86509, -122.57754), (37.86487, -122.57735), (37.86464, -122.57717), (37.86441, -122.57698), (37.86419, -122.57680),
        (37.86396, -122.57661), (37.86374, -122.57643), (37.86350, -122.57626), (37.86324, -122.57629), (37.86301, -122.57640), (37.86285, -122.57668),
        (37.86286, -122.57699), (37.86294, -122.57732), (37.86310, -122.57758), (37.86330, -122.57781), (37.86350, -122.57804), (37.86370, -122.57827),
        (37.86390, -122.57850), (37.86410, -122.57873), (37.86429, -122.57896), (37.86449, -122.57919), (37.86446, -122.57952), (37.86442, -122.57986),
        (37.86438, -122.58020), (37.86434, -122.58053), (37.86437, -122.58085), (37.86454, -122.58112), (37.86470, -122.58139), (37.86486, -122.58166),
        (37.86503, -122.58193), (37.86519, -122.58220), (37.86513, -122.58252), (37.86504, -122.58284), (37.86494, -122.58316), (37.86483, -122.58346),
        (37.86466, -122.58373), (37.86450, -122.58400), (37.86433, -122.58427), (37.86417, -122.58454), (37.86410, -122.58483), (37.86419, -122.58515),
        (37.86427, -122.58548), (37.86435, -122.58580), (37.86443, -122.58613), (37.86451, -122.58645), (37.86471, -122.58668), (37.86494, -122.58683),
        (37.86520, -122.58691), (37.86547, -122.58699), (37.86573, -122.58707), (37.86599, -122.58715), (37.86625, -122.58722), (37.86651, -122.58730),
        (37.86678, -122.58738), (37.86704, -122.58746), (37.86730, -122.58754), (37.86756, -122.58762), (37.86780, -122.58773), (37.86795, -122.58802),
        (37.86809, -122.58831), (37.86823, -122.58860), (37.86847, -122.58875), (37.86871, -122.58891), (37.86895, -122.58906), (37.86919, -122.58921),
    ]
}

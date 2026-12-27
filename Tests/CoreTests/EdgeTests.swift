import Foundation
import XCTest
@testable import DriveCore

/// The numbers in the rules, tried just below and just above. ci/every_line.py found each of these unwatched.
final class EdgeTests: XCTestCase {
    private let noon = Date(timeIntervalSince1970: 1_797_600_000)
    private let home = Spot(latitude: 37.80, longitude: -122.45)
    private let us = Locale(identifier: "en_US")

    private func at(_ north: Double, _ east: Double = 0) -> Spot {
        Spot(latitude: home.latitude + north / 111_195, longitude: home.longitude + east / (111_195 * cos(home.latitude * .pi / 180)))
    }

    private func drive(_ name: String = "Coast", seconds: Double = 600, meters: Double = 5000, path: [Spot]? = nil, days: Double = 0) -> Drive {
        Drive(name: name, start: noon + days * 86_400, end: noon + days * 86_400 + seconds, meters: meters, path: path ?? [home, at(5000)], color: 0)
    }

    private func inFolder(_ body: (DriveFiles, URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(DriveFiles(folder: folder), folder)
    }

    // MARK: Readings from the GPS

    /// Whether a second reading counts, some meters and seconds after the first.
    private func counts(_ meters: Double, after seconds: Double = 10, accuracy: Double = 5, speed: Double? = nil) -> Bool {
        var tracker = DriveTracker(started: noon)
        tracker.take(Fix(spot: home, time: noon, accuracy: 5))
        return tracker.take(Fix(spot: at(meters), time: noon + seconds, accuracy: accuracy, speed: speed)) != nil
    }

    func testWhichReadingsCount() {
        XCTAssertTrue(counts(100, accuracy: 0))
        XCTAssertTrue(counts(100, accuracy: 50))
        XCTAssertFalse(counts(100, accuracy: 50.5))
        XCTAssertTrue(counts(100, speed: 0.7))
        XCTAssertTrue(counts(100, speed: 0.75))
        XCTAssertFalse(counts(100, speed: 0.69), "standing still")
        XCTAssertTrue(counts(100, speed: -1), "the phone doesn't know its speed")
        XCTAssertTrue(counts(8.5))
        XCTAssertFalse(counts(7.5), "a parked car seems to wander")
        XCTAssertTrue(counts(25, accuracy: 40))
        XCTAssertFalse(counts(23, accuracy: 40), "a vague reading has to be farther away")
        XCTAssertTrue(counts(89, after: 1))
        XCTAssertFalse(counts(90.5, after: 1), "faster than any car")
        XCTAssertFalse(counts(100, after: 0))
        for (early, isKept) in [(5.0, true), (5.5, false)] {
            var tracker = DriveTracker(started: noon)
            XCTAssertEqual(tracker.take(Fix(spot: home, time: noon - early, accuracy: 5)) != nil, isKept, "\(early) seconds before the start")
        }
    }

    func testTheShortestDriveIsATenthOfAMile() {
        func isTooShort(_ meters: Double) -> Bool { DriveTracker(started: noon, points: [.init(spot: home, time: noon), .init(spot: at(meters), time: noon + 60)]).isTooShort }
        XCTAssertTrue(isTooShort(158))
        XCTAssertFalse(isTooShort(162))
    }

    /// Three minutes for finding a space still count, to the second.
    func testParkingTime() {
        func points(_ wait: Double) -> Int {
            DriveTracker(started: noon, points: [.init(spot: home, time: noon), .init(spot: at(5000), time: noon + 300), .init(spot: at(5030), time: noon + 300 + wait)]).endedWhereParked().points.count
        }
        XCTAssertEqual(points(180), 3)
        XCTAssertEqual(points(181), 2)
    }

    /// After "Keep going" a reading beside the parked car isn't driving yet.
    func testKeepGoingRemembersWhereTheCarStands() {
        let old = DriveTracker(started: noon, points: [.init(spot: home, time: noon), .init(spot: at(5000), time: noon + 300)]), now = noon + 1800
        var again = DriveTracker(started: old.started, points: old.points, now: now)
        again.take(Fix(spot: at(5030), time: now + 300, accuracy: 5))
        XCTAssertTrue(again.hasParked(at: now + 1200))
        again.take(Fix(spot: at(5200), time: now + 400, accuracy: 5))
        XCTAssertFalse(again.hasParked(at: now + 1200))
    }

    // MARK: One drive

    func testTheAverageOfOddDrives() {
        XCTAssertEqual(drive(seconds: 0).metersPerSecond, 0)
        XCTAssertEqual(drive(seconds: -60).seconds, 0, "the clock was set back")
        XCTAssertEqual(drive(seconds: 1, meters: 20).metersPerSecond, 20)
        XCTAssertFalse(drive().needsName)
    }

    func testBendsOfThreeMetersStay() {
        XCTAssertEqual(drive(path: [home, at(500, 2.9), at(1000)]).path.count, 2)
        XCTAssertEqual(drive(path: [home, at(500, 3.2), at(1000)]).path.count, 3)
        XCTAssertEqual(drive(path: [home, at(500), at(1000), at(1500)]).path.count, 2, "a straight road needs only its ends")
        XCTAssertEqual(drive(path: [home, at(1500), at(1000)]).path.count, 3, "past the end and back again")
        XCTAssertEqual(Path.length([]), 0)
    }

    func testTheTimeOfDayInAName() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = us
        let midnight = calendar.startOfDay(for: noon)
        for (hour, part) in [(3, "night"), (4, "morning"), (11, "morning"), (12, "afternoon"), (16, "afternoon"), (17, "evening"), (20, "evening"), (21, "night"), (0, "night")] {
            XCTAssertEqual(DriveName.plain(midnight + Double(hour) * 3600, calendar: calendar), "Friday \(part) drive", "\(hour) o’clock")
        }
    }

    func testWhatIsALoop() {
        XCTAssertFalse(DriveName.isLoop([]))
        XCTAssertTrue(DriveName.isLoop([home, at(9000), at(1590)]))
        XCTAssertFalse(DriveName.isLoop([home, at(9000), at(1610)]), "a mile from where it began")
        XCTAssertTrue(DriveName.isLoop([home, at(3200), at(1500)]))
        XCTAssertFalse(DriveName.isLoop([home, at(2900), at(1500)]), "hardly farther out than back")
    }

    func testDistances() {
        XCTAssertEqual([Distance.miles.short, Distance.kilometers.short], ["mi", "km"])
        XCTAssertEqual(Distance.kilometers.speed(1000, locale: us), "3,600")
        XCTAssertEqual(["en_US", "en_GB", "de_DE", "en_AU"].map { Distance.usual(Locale(identifier: $0)) }, [.miles, .miles, .kilometers, .kilometers])
        XCTAssertEqual(drive().rows(.miles).count, 3)
    }

    // MARK: The road sign

    func testTheRoadSignLooksUpEightPlaces() {
        let far = (1...10).map { index in drive("Place \(index)", path: [home, at(Double(index) * 10_000)]) }
        XCTAssertEqual(SignPlace.farthest(far).map(\.driveName), (3...10).reversed().map { "Place \($0)" })
        let close = [drive("Far", path: [home, at(50_000)]), drive("A little nearer", path: [home, at(46_010)]), drive("Nearer", path: [home, at(45_900)])]
        XCTAssertEqual(SignPlace.farthest(close).map(\.driveName), ["Far", "Nearer"])
        XCTAssertTrue(SignPlace.farthest([drive(path: [home])]).isEmpty, "went nowhere")
    }

    // MARK: Files

    func testAFileSaysItsFormat() throws {
        try inFolder { files, folder in
            var old = drive()
            old.format = nil
            try files.save(old)
            let words = try String(contentsOf: folder.appendingPathComponent("drives/\(old.id.uuidString).json"), encoding: .utf8)
            XCTAssertTrue(words.contains("\"format\":1"), "version 1.0 writes format 1: \(words)")
        }
    }

    func testHundredsOfFilesAreEachReadOnce() throws {
        try inFolder { files, _ in
            let all = (0..<450).map { drive("Drive \($0)", days: Double($0)) }
            for drive in all { try files.save(drive) }
            let back = files.load()
            XCTAssertEqual(back.count, 450)
            XCTAssertEqual(Set(back), Set(all))
        }
    }

    /// The battery can die in the middle of a line, and the drive goes on after it.
    func testABrokenLineIsSkipped() throws {
        try inFolder { files, folder in
            try "1,1797600000.0\n1797600001.0,37.8\n1797600002.0,37.8,-122.45\n1797600003.0,37.8,-122.45,9\n".write(to: folder.appendingPathComponent("current.txt"), atomically: true, encoding: .utf8)
            XCTAssertEqual(files.readCurrent()?.points, [.init(spot: home, time: noon + 2)])
        }
    }

    // MARK: Home stays hidden

    /// Also on a road that runs east. What is shared lies on the road, half a mile in from both ends.
    func testHidingHomeOnARoadToTheEast() throws {
        let path = (0...50).map { at(0, Double($0) * 200) }
        let hidden = try XCTUnwrap(Path.hidingEnds(path, by: 805))
        XCTAssertEqual(hidden[0].meters(to: at(0, 805)), 0, accuracy: 2)
        XCTAssertEqual(hidden.last!.meters(to: at(0, 10_000 - 805)), 0, accuracy: 2)
    }

    func testHowShortADriveCanHideHome() {
        func shared(_ meters: Double) -> [Spot]? { Path.hidingEnds((0...200).map { at(Double($0) / 200 * meters) }, by: 805) }
        XCTAssertNil(shared(1950), "too little would be left")
        XCTAssertNotNil(shared(2100))
    }

    /// The text a road is kept as gives back every step, however small or large.
    func testEveryStepOfALineComesBack() {
        var path = [Spot(latitude: 0, longitude: 0)], lat = 0, lon = 0
        for step in [0, 1, 15, 16, 17, 31, 32, 33, 511, 512, 513, 16_383, 16_384, 1_000_000] {
            for (a, b) in [(step, 0), (0, step), (-step, step)] {
                (lat, lon) = (lat + a, lon + b)
                path.append(Spot(latitude: Double(lat) / 1e5, longitude: Double(lon) / 1e5))
            }
        }
        XCTAssertEqual(Path.decode(Path.encode(path)), path)
        XCTAssertEqual(Path.encode([Spot(latitude: 38.5, longitude: -120.2), Spot(latitude: 40.7, longitude: -120.95), Spot(latitude: 43.252, longitude: -126.453)]), "_p~iF~ps|U_ulLnnqC_mqNvxq`@", "the example Google published with the format")
    }

    /// A damaged line gives what can be read, and no made-up place after it.
    func testADamagedLineStopsWhereItIsDamaged() {
        let good = Spot(latitude: 38.5, longitude: -120.2)
        for damage in [" ", "\u{1}??", "_p~", String(repeating: "~", count: 40) + "??"] { XCTAssertEqual(Path.decode("_p~iF~ps|U" + damage), [good], damage) }
    }
}

import XCTest
@testable import DriveCore

final class CoreTests: XCTestCase {
    let noon = Date(timeIntervalSince1970: 1_797_600_000)
    let home = Spot(latitude: 37.80, longitude: -122.45)

    /// A point some meters north and east of home.
    func at(_ north: Double, _ east: Double = 0) -> Spot {
        Spot(latitude: home.latitude + north / 111_195, longitude: home.longitude + east / (111_195 * cos(home.latitude * .pi / 180)))
    }

    /// Drives north at a steady speed with one reading a second.
    func drive(_ tracker: inout DriveTracker, seconds: Int, speed: Double, from: Double = 0, after: TimeInterval = 0) {
        for s in 0...seconds {
            tracker.take(Fix(spot: at(from + Double(s) * speed), time: noon + after + Double(s), accuracy: 5))
        }
    }

    // MARK: Recording

    func testMeasuresASteadyDrive() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 600, speed: 20)
        XCTAssertEqual(t.meters, 12_000, accuracy: 30)
        XCTAssertFalse(t.isTooShort)
        XCTAssertFalse(t.hasParked(at: noon + 700))
    }

    func testAParkedCarThatSeemsToWanderAddsNoMiles() {
        var t = DriveTracker(started: noon)
        for s in 0..<1200 { t.take(Fix(spot: at(Double.random(in: -3...3), Double.random(in: -3...3)), time: noon + Double(s), accuracy: 8)) }
        XCTAssertEqual(t.meters, 0, accuracy: 20)
        XCTAssertTrue(t.isTooShort)
    }

    func testBadReadingsAreIgnored() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 60, speed: 20)
        let before = t
        XCTAssertNil(t.take(Fix(spot: at(1200), time: noon + 61, accuracy: -1)))
        XCTAssertNil(t.take(Fix(spot: at(1200), time: noon + 61, accuracy: 400)))
        XCTAssertNil(t.take(Fix(spot: at(9000), time: noon + 61, accuracy: 5)), "a jump across town")
        XCTAssertNil(t.take(Fix(spot: at(1300), time: noon + 30, accuracy: 5)), "older than the last one")
        XCTAssertNil(t.take(Fix(spot: at(0), time: noon - 60, accuracy: 5)), "from before the drive")
        XCTAssertEqual(t, before)
    }

    func testALongTunnelIsBridged() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 60, speed: 20)
        t.take(Fix(spot: at(1200 + 6000), time: noon + 60 + 300, accuracy: 10))
        XCTAssertEqual(t.meters, 7200, accuracy: 20)
    }

    // MARK: Forgetting to end

    func testSavesAfterTwentyMinutesParkedAndEndsWhereParked() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 600, speed: 20)
        for s in stride(from: 601, to: 1900, by: 1) { t.take(Fix(spot: at(12_000 + Double.random(in: -12...12)), time: noon + Double(s), accuracy: 10, speed: s % 20 == 0 ? 1.5 : 0.2)) }
        XCTAssertFalse(t.hasParked(at: noon + 600 + 19 * 60))
        XCTAssertTrue(t.hasParked(at: noon + 600 + 20 * 60 + 5))
        let ended = t.endedWhereParked()
        XCTAssertLessThanOrEqual(ended.lastTime, noon + 600 + 180)
        XCTAssertGreaterThan(ended.lastTime, noon + 590)
        XCTAssertEqual(ended.meters, 12_000, accuracy: 700)
    }

    func testParkedWithNoReadingsAtAll() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 600, speed: 20)
        XCTAssertTrue(t.hasParked(at: noon + 600 + 21 * 60))
        XCTAssertEqual(t.endedWhereParked().lastTime, noon + 600)
    }

    func testCreepingTrafficIsNotParked() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 300, speed: 20)
        // Ten meters every minute for an hour.
        for m in 1...60 {
            t.take(Fix(spot: at(6000 + Double(m) * 10), time: noon + 300 + Double(m) * 60, accuracy: 6))
            XCTAssertFalse(t.hasParked(at: noon + 300 + Double(m) * 60), "minute \(m)")
        }
    }

    func testAShortStopKeepsTheDriveGoing() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 300, speed: 20)
        XCTAssertFalse(t.hasParked(at: noon + 300 + 15 * 60))
        drive(&t, seconds: 300, speed: 20, from: 6000, after: 300 + 15 * 60)
        XCTAssertEqual(t.meters, 12_000, accuracy: 60)
    }

    func testKeepGoingGivesAFreshTwentyMinutes() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 300, speed: 20)
        let now = noon + 300 + 25 * 60
        XCTAssertTrue(t.hasParked(at: now))
        let again = DriveTracker(started: t.started, points: t.points, now: now)
        XCTAssertEqual(again.meters, t.meters, accuracy: 0.001)
        XCTAssertFalse(again.hasParked(at: now + 19 * 60))
        XCTAssertTrue(again.hasParked(at: now + 20 * 60))
    }

    // MARK: Paths

    func testTheSavedLineKeepsItsShape() {
        let path = (0..<500).map { at(Double($0) * 20, 300 * sin(Double($0) / 25)) }
        let back = Path.decode(Path.encode(path))
        XCTAssertEqual(back.count, path.count)
        for (a, b) in zip(path, back) { XCTAssertLessThan(a.meters(to: b), 1) }
        let small = Path.simplify(path, tolerance: 3)
        XCTAssertLessThan(small.count, 150)
        XCTAssertEqual(Path.length(small), Path.length(path), accuracy: Path.length(path) * 0.01)
        XCTAssertEqual(small.first, path.first)
        XCTAssertEqual(small.last, path.last)
        XCTAssertEqual(Path.decode("not a line \u{1}").count >= 0, true)
    }

    func testHidingHomeCutsHalfAMileOffEachEnd() throws {
        let path = (0...500).map { at(Double($0) * 20) }
        let hidden = try XCTUnwrap(Path.hidingEnds(path, by: 805))
        XCTAssertEqual(Path.length(hidden), 10_000 - 1610, accuracy: 15)
        XCTAssertEqual(hidden[0].meters(to: path[0]), 805, accuracy: 5)
        XCTAssertEqual(hidden.last!.meters(to: path.last!), 805, accuracy: 5)
        XCTAssertNil(Path.hidingEnds(Array(path.prefix(80)), by: 805), "too short to hide")
        XCTAssertNil(Path.hidingEnds([], by: 805))
    }

    // MARK: Free and paid

    func list(_ count: Int, paid: Bool = false) -> DriveList {
        DriveList((0..<count).map { Drive(name: "Drive \($0)", start: noon + Double($0) * 86_400, end: noon + Double($0) * 86_400 + 600, meters: 1000, path: [home, at(1000)], color: 0) }.shuffled(), isPaid: paid)
    }

    func testFreeOpensTheLatestTen() {
        XCTAssertEqual(list(10).gray.count, 0)
        let eleven = list(11)
        XCTAssertEqual(eleven.gray.map(\.name), ["Drive 0"])
        XCTAssertEqual(eleven.open.first?.name, "Drive 10")
        XCTAssertEqual(eleven.meters, 11_000)
        XCTAssertEqual(list(21).gray.count, 11)
        XCTAssertEqual(list(21, paid: true).gray.count, 0)
    }

    func testDeletingADriveOpensAnOlderOne() {
        var eleven = list(11)
        eleven.remove(eleven.drives[0].id)
        XCTAssertTrue(eleven.gray.isEmpty)
    }

    // MARK: The person's own road sign

    private func straight(_ name: String, east meters: Double, from start: Spot = Spot(latitude: 0, longitude: 0), own: Bool = false) -> Drive {
        let spots = (0...20).map { Spot(latitude: start.latitude, longitude: start.longitude + meters / 111_195 * Double($0) / 20) }
        var drive = Drive(name: name, start: Date(timeIntervalSince1970: 1_800_000_000), end: Date(timeIntervalSince1970: 1_800_003_600), meters: meters, path: spots, color: 0)
        drive.hasOwnName = own
        return drive
    }

    func testTheRoadSignHasTheFarthestPlacesWithTheNearestOnTop() {
        let drives = [10_000.0, 80_000, 30_000, 60_000, 20_000].map { straight("\(Int($0))", east: $0) }
        let places = SignPlace.farthest(drives), rows = SignPlace.rows(places, towns: [:])
        XCTAssertEqual(rows.map(\.name), ["20000", "30000", "60000", "80000"])
        XCTAssertEqual(rows.map { Distance.kilometers.onSign($0.meters) }, ["20", "30", "60", "80"])
    }

    func testAPlaceIsOnTheRoadSignOnce() {
        let places = SignPlace.farthest([straight("Monday", east: 30_000), straight("Tuesday", east: 30_500), straight("Beach", east: 90_000), straight("Far beach", east: 98_000)])
        XCTAssertEqual(places.map(\.driveName), ["Far beach", "Beach", "Tuesday"], "two drives to the same spot count once")
        let town = Dictionary(uniqueKeysWithValues: places.prefix(2).map { ($0.id, "Long Beach") })
        XCTAssertEqual(SignPlace.rows(places, towns: town).map(\.name), ["Tuesday", "Long Beach"], "and so do two spots in one town")
    }

    func testTheRoadSignSaysWhatThePersonCalledIt() {
        let own = straight("Grandma", east: 50_000, own: true), plain = straight("Saturday morning drive", east: 20_000)
        let rows = SignPlace.rows(SignPlace.farthest([own, plain]), towns: [own.id: "Fresno", plain.id: "Madera"])
        XCTAssertEqual(rows.map(\.name), ["Madera", "Grandma"])
    }

    /// There and back again counts the way there, not the whole loop.
    func testTheRoadSignCountsTheWayThere() {
        let there = straight("Lake", east: 40_000).path
        let loop = Drive(name: "Lake", start: .distantPast, end: .distantPast, meters: 80_000, path: there + there.reversed(), color: 0)
        XCTAssertEqual(SignPlace.farthest([loop]).first?.meters ?? 0, 40_000, accuracy: 200)
        XCTAssertEqual(Distance.miles.onSign(300), "1", "a sign never says 0")
        XCTAssertTrue(SignPlace.farthest([]).isEmpty)
    }

    // MARK: Words

    /// It said "half mile" to people who picked kilometers.
    func testHidingHomeIsExplainedInTheUnitsPicked() {
        XCTAssertEqual(Distance.miles.homeCut, "Cuts the first and last half mile")
        XCTAssertEqual(Distance.kilometers.homeCut, "Cuts the first and last 800 m")
        XCTAssertEqual(Distance.miles.homeCutEveryDrive, "Cuts the first and last half mile of every drive")
        XCTAssertEqual(Distance.kilometers.homeCutEveryDrive, "Cuts the first and last 800 m of every drive")
        XCTAssertEqual(Path.nearHome, 800, accuracy: 10)
    }

    func testNumbers() {
        let us = Locale(identifier: "en_US"), german = Locale(identifier: "de_DE")
        XCTAssertEqual(Distance.miles.number(59.9 * 1609.344, locale: us), "59.9")
        XCTAssertEqual(Distance.miles.number(286.4 * 1609.344, locale: us), "286")
        XCTAssertEqual(Distance.miles.number(12_345 * 1609.344, locale: us), "12,345")
        XCTAssertEqual(Distance.miles.number(1_234_567 * 1609.344, locale: us), "1,234,567")
        XCTAssertEqual(Distance.miles.number(99.97 * 1609.344, locale: us), "100")
        XCTAssertEqual(Distance.kilometers.number(1500, locale: us), "1.5")
        XCTAssertEqual(Distance.miles.speed(12.07, locale: us), "27")
        XCTAssertEqual(Distance.kilometers.number(1500, locale: german), "1,5")
        XCTAssertEqual(Distance.kilometers.number(12_345_000, locale: german), "12.345")
        XCTAssertEqual(Clock.hours(2 * 3600 + 14 * 60), "2:14")
        XCTAssertEqual(Clock.hours(38 * 60), "0:38")
        XCTAssertEqual(Clock.hours(2 * 3600 + 5 * 60, locale: Locale(identifier: "ar_SA")), "٢:٠٥", "the same digits as everything beside it")
        XCTAssertEqual(2026.plain(Locale(identifier: "en_US")), "2026")
        XCTAssertEqual(Clock.words(2 * 3600 + 14 * 60), "2 hours 14 minutes")
        XCTAssertEqual(Clock.words(60), "1 minute")
        XCTAssertEqual(Clock.words(3600), "1 hour")
    }

    /// Which December 19 was it? Only an older year has to be said.
    func testAnOldDriveSaysItsYear() throws {
        let calendar = Month.calendar(TimeZone(identifier: "America/Los_Angeles")!), us = Locale(identifier: "en_US")
        func date(_ year: Int, _ month: Int, _ day: Int) -> Date { calendar.date(from: .init(year: year, month: month, day: day, hour: 14))! }
        let start = date(2026, 12, 19)
        let drive = Drive(name: "Coast road", start: start, end: start + 600, meters: 5000, path: [], color: 0)
        XCTAssertEqual(drive.day(now: date(2026, 12, 31), locale: us, calendar: calendar), "Saturday, December 19")
        XCTAssertEqual(drive.day(now: date(2027, 1, 1), locale: us, calendar: calendar), "Saturday, December 19, 2026")
        // Saudi iPhones can count in the Islamic calendar. The posters don't, so the days don't either.
        XCTAssertTrue(drive.day(now: start, locale: Locale(identifier: "ar_SA@calendar=islamic-umalqura")).contains("ديسمبر"))
    }

    func testNames() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        utc.locale = Locale(identifier: "en_US")
        XCTAssertEqual(DriveName.plain(noon, calendar: utc), "Friday afternoon drive")
        XCTAssertEqual(DriveName.from(start: "San Francisco", far: "Stinson Beach", end: "San Francisco", isLoop: true), "Stinson Beach loop")
        XCTAssertEqual(DriveName.from(start: "Oakland", far: "Napa", end: "Napa", isLoop: false), "Oakland to Napa")
        XCTAssertEqual(DriveName.from(start: "Napa", far: "Napa", end: "Napa", isLoop: false), "Around Napa")
        XCTAssertNil(DriveName.from(start: nil, far: nil, end: nil, isLoop: false))
        XCTAssertTrue(DriveName.isLoop([home, at(9000), at(100)]))
        XCTAssertFalse(DriveName.isLoop([home, at(9000)]))
    }

    func testExport() {
        let text = GPX.file([Drive(name: "A & B <3", start: noon, end: noon + 60, meters: 10, path: [home], color: 0)])
        XCTAssertTrue(text.contains("<name>A &amp; B &lt;3</name>"))
        XCTAssertTrue(text.contains("<trkpt lat=\"37.80000\" lon=\"-122.45000\"/>"))
        XCTAssertNotNil(try? XMLDocumentCheck.parse(text))
    }

    // MARK: Files

    func testFilesSurviveAndAHalfWrittenLineIsSkipped() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = try DriveFiles(folder: folder)
        var one = list(1).drives[0]
        try files.save(one)
        one.name = "Renamed"
        try files.save(one)
        XCTAssertEqual(files.load(), [one])

        XCTAssertNil(files.readCurrent())
        var t = DriveTracker(started: noon)
        try files.beginCurrent(t)
        for s in 0..<50 { if let p = t.take(Fix(spot: at(Double(s) * 20), time: noon + Double(s), accuracy: 5)) { try files.addToCurrent(p) } }
        let read = try XCTUnwrap(files.readCurrent())
        XCTAssertEqual(DriveTracker(started: read.started, points: read.points).meters, t.meters, accuracy: 0.01)

        let handle = try FileHandle(forWritingTo: folder.appendingPathComponent("current.txt"))
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("17976000".utf8))
        try handle.close()
        XCTAssertEqual(files.readCurrent()?.points.count, 50)

        try files.deleteEverything()
        XCTAssertTrue(files.load().isEmpty)
        XCTAssertNil(files.readCurrent())
    }

    /// Files exactly as version 1.0 writes them. Never change these texts: every later version has to open them.
    func testOpensDrivesSavedByVersionOne() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = try DriveFiles(folder: folder)
        let id = "3F2504E0-4F89-41D3-9A0C-0305E82C3301"
        let saved = #"{"format":1,"id":"\#(id)","name":"Coast road","needsName":false,"hasOwnName":true,"start":819300000,"end":819301800,"meters":20000,"line":"_p~iF~ps|U_ulLnnqC","color":2}"#
        try saved.write(to: folder.appendingPathComponent("drives/\(id).json"), atomically: true, encoding: .utf8)
        let drive = try XCTUnwrap(files.load().first)
        XCTAssertEqual([drive.name, drive.id.uuidString], ["Coast road", id])
        XCTAssertEqual(drive.path.count, 2)
        XCTAssertEqual(drive.seconds, 1800)
        XCTAssertEqual(drive.format, 1)

        try "1,1797600000.0\n1797600001.0,37.8,-122.45\n1797600011.0,37.802,-122.45\n".write(to: folder.appendingPathComponent("current.txt"), atomically: true, encoding: .utf8)
        XCTAssertEqual(files.readCurrent()?.points.count, 2)
    }

    func testAFileItCannotReadStaysOnThePhone() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = try DriveFiles(folder: folder)
        let strange = folder.appendingPathComponent("drives/later.json")
        try #"{"format":9}"#.write(to: strange, atomically: true, encoding: .utf8)
        try files.save(list(1).drives[0])
        XCTAssertEqual(files.load().count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: strange.path))
    }

    /// Ten minutes without a signal, in a tunnel for example. The drive goes on where the signal comes back.
    func testLosingTheSignalKeepsTheDriveGoing() {
        var t = DriveTracker(started: noon)
        for s in 0..<60 { t.take(Fix(spot: at(Double(s) * 20), time: noon + Double(s), accuracy: 5, speed: 20)) }
        t.take(Fix(spot: at(1400), time: noon + 61, accuracy: 900, speed: nil))
        XCTAssertFalse(t.hasParked(at: noon + 660))
        XCTAssertNotNil(t.take(Fix(spot: at(13_200), time: noon + 660, accuracy: 5, speed: 20)))
        XCTAssertEqual(t.meters, 13_200, accuracy: 30)
    }

    func testEndTimeNeverComesBeforeTheLastPoint() {
        var t = DriveTracker(started: noon)
        drive(&t, seconds: 100, speed: 20)
        XCTAssertEqual(Drive(t, end: noon + 50, color: 0).end, noon + 100)
    }
}

/// Checks that the text is well-formed by counting tags. The full XML parser isn't part of Swift on Linux.
enum XMLDocumentCheck {
    struct Broken: Error {}
    static func parse(_ text: String) throws {
        for tag in ["gpx", "trk", "trkseg", "name", "desc"] where text.components(separatedBy: "</\(tag)>").count != 2 { throw Broken() }
    }
}

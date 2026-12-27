import Foundation
import XCTest
@testable import DriveCore

/// A drive from the tap on "Start a drive" until it is over, with a made-up clock. Closing the app is opening the files again.
final class RecordingTests: XCTestCase {
    private var folder: URL!
    private let noon = Date(timeIntervalSince1970: 1_797_600_000)
    private let minute: TimeInterval = 60

    override func setUp() { folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private func open() throws -> Recording { Recording(files: try DriveFiles(folder: folder)) }

    private func fix(_ meters: Double, at time: Date, speed: Double = 20) -> Fix {
        Fix(spot: Spot(latitude: 37.8 + meters / 111_195, longitude: -122.45), time: time, accuracy: 5, speed: speed)
    }

    /// Begins at noon and drives for a while at 20 meters a second.
    private func onTheRoad(seconds: Int = 300) throws -> Recording {
        var recording = try open()
        recording.begin(at: noon)
        for second in 1...seconds { XCTAssertTrue(recording.take(fix(Double(second) * 20, at: noon + Double(second)))) }
        return recording
    }

    func testADriveIsWrittenDownFromItsFirstMoment() throws {
        var recording = try open()
        XCTAssertNil(recording.tracker)
        XCTAssertFalse(recording.isWaiting)
        recording.begin(at: noon)
        XCTAssertEqual(recording.tracker, DriveTracker(started: noon))
        XCTAssertFalse(recording.isWaiting, "it is going, not waiting")
        // The battery dies before the first reading, and again after a few.
        var after = try open()
        XCTAssertTrue(after.isWaiting)
        XCTAssertEqual(after.recover(at: noon + 5, isAllowed: true), .goesOn)
        XCTAssertEqual(after.tracker?.started, noon)
        XCTAssertTrue(after.take(fix(20, at: noon + 6)))
        XCTAssertTrue(after.take(fix(60, at: noon + 8)))
        XCTAssertEqual(try open().files.readCurrent()?.points, after.tracker?.points)
        XCTAssertEqual(after.tracker?.points.count, 2)
    }

    func testAReadingThatChangesNothingIsNotWrittenDown() throws {
        var recording = try open()
        XCTAssertFalse(recording.take(fix(0, at: noon)), "no drive is on")
        XCTAssertFalse(recording.isWaiting)
        recording = try onTheRoad(seconds: 10)
        let before = recording.tracker
        XCTAssertFalse(recording.take(fix(230, at: noon + 11, speed: 0)), "standing still")
        XCTAssertEqual(recording.tracker, before)
        XCTAssertEqual(recording.files.readCurrent()?.points.count, 10)
    }

    /// The time at the end of a drive: until now when it was just driving, until it stopped when that was a while ago.
    func testEndingLateDoesNotCountTheTimeSatStill() throws {
        let stopped = noon + 300
        for (wait, end) in [(0, stopped), (179, stopped + 179), (180, stopped), (181, stopped), (5 * minute, stopped), (15 * minute, stopped), (19 * minute, stopped)] {
            var recording = try onTheRoad()
            let tracker = try XCTUnwrap(recording.tracker)
            // The phone may go on sending readings from the parked car.
            if wait > 60 { XCTAssertFalse(recording.take(fix(6003, at: stopped + 60, speed: 0))) }
            XCTAssertEqual(recording.end(at: stopped + wait), .init(tracker: tracker, end: end, by: .you), "\(wait) seconds after stopping")
            XCTAssertNil(recording.tracker)
            XCTAssertTrue(recording.isWaiting, "what was written down stays until the drive is saved")
            XCTAssertNil(recording.end(at: stopped + wait), "only once")
        }
    }

    func testAParkedCarEndsTheDriveAfterTwentyMinutes() throws {
        var recording = try onTheRoad()
        let tracker = try XCTUnwrap(recording.tracker), rested = try XCTUnwrap((0..<1200).first { tracker.hasParked(at: noon + 1200 + Double($0)) })
        XCTAssertNil(recording.endIfParked(at: noon + 1200 + Double(rested) - 1))
        XCTAssertEqual(recording.tracker, tracker, "still going")
        XCTAssertEqual(recording.endIfParked(at: noon + 1200 + Double(rested)), .init(tracker: tracker, end: noon + 300, by: .parked))
        XCTAssertNil(recording.tracker)
        XCTAssertNil(recording.endIfParked(at: noon + 9999), "only once")
    }

    /// A walk around the parked car after a while isn't part of the drive.
    func testWanderingAroundTheParkedCarIsCutOff() throws {
        var recording = try onTheRoad()
        let drive = try XCTUnwrap(recording.tracker)
        XCTAssertTrue(recording.take(fix(6010, at: noon + 300 + 10 * minute, speed: 1)))
        let over = try XCTUnwrap(recording.endIfParked(at: noon + 300 + 21 * minute))
        XCTAssertEqual(over, .init(tracker: DriveTracker(started: noon, points: drive.points), end: noon + 300, by: .parked))
    }

    func testLocationSwitchedOffSavesWhatThereIs() throws {
        var recording = try onTheRoad()
        let tracker = try XCTUnwrap(recording.tracker)
        XCTAssertEqual(recording.interrupt(), .init(tracker: tracker, end: noon + 300, by: .interrupted))
        XCTAssertNil(recording.tracker)
        XCTAssertNil(recording.interrupt())
    }

    func testStoppingWithoutSavingLeavesNothing() throws {
        var recording = try onTheRoad(seconds: 3)
        recording.throwAway()
        XCTAssertNil(recording.tracker)
        XCTAssertFalse(recording.isWaiting)
        XCTAssertEqual(recording.recover(at: noon + 10, isAllowed: true), .nothing)
    }

    /// The battery died or the app was closed. Opened again soon, the drive goes on. Later, or without location, it is over.
    func testAfterACrash() throws {
        let drive = try XCTUnwrap(try onTheRoad().tracker)
        let over = Recording.Found.over(.init(tracker: drive, end: noon + 300, by: .interrupted))
        var soon = try open()
        XCTAssertEqual(soon.recover(at: noon + 300 + 15 * minute, isAllowed: true), .goesOn)
        XCTAssertEqual(soon.tracker, drive)
        XCTAssertTrue(soon.take(fix(6400, at: noon + 300 + 16 * minute)))
        XCTAssertEqual(try open().files.readCurrent()?.points.count, 301)
        soon.throwAway()
        _ = try onTheRoad()
        for (wait, isAllowed) in [(15 * minute, false), (21 * minute, true), (300 * minute, true)] {
            var later = try open()
            XCTAssertEqual(later.recover(at: noon + 300 + wait, isAllowed: isAllowed), over)
            XCTAssertNil(later.tracker)
            XCTAssertTrue(later.isWaiting, "until it is saved")
        }
    }

    func testKeepGoingCarriesTheSameDriveOn() throws {
        var recording = try onTheRoad()
        let old = try XCTUnwrap(recording.endIfParked(at: noon + 60 * minute)).tracker
        recording.files.dropCurrent()
        let now = noon + 60 * minute
        try recording.carryOn(old, now: now)
        XCTAssertEqual(recording.tracker, DriveTracker(started: noon, points: old.points, now: now))
        XCTAssertNil(recording.endIfParked(at: now + 19 * minute), "twenty fresh minutes")
        XCTAssertEqual(try open().files.readCurrent()?.points, old.points, "also after the battery dies now")
    }

    /// With no room the drive still records, and is written down whole as soon as there is some.
    func testAFullPhone() throws {
        var recording = try open()
        let gone = folder.appendingPathExtension("gone")
        try FileManager.default.moveItem(at: folder, to: gone) // now writing fails, like on a full phone
        XCTAssertThrowsError(try recording.carryOn(DriveTracker(started: noon), now: noon))
        XCTAssertNil(recording.tracker, "it can't go on, and the saved drive has to stay")
        recording.begin(at: noon)
        XCTAssertTrue(recording.take(fix(20, at: noon + 1)))
        XCTAssertTrue(recording.take(fix(40, at: noon + 2)))
        try FileManager.default.moveItem(at: gone, to: folder)
        XCTAssertNil(recording.files.readCurrent())
        XCTAssertTrue(recording.take(fix(60, at: noon + 3)))
        XCTAssertEqual(recording.files.readCurrent()?.started, noon)
        XCTAssertEqual(recording.files.readCurrent()?.points, recording.tracker?.points)
        XCTAssertEqual(recording.tracker?.points.count, 3)
    }
}

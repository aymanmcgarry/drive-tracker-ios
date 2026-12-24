import Foundation
import XCTest
@testable import DriveCore

/// Awkward drives played back reading by reading, and more drives than anyone will have.
final class ReplayTests: XCTestCase {
    private let home = Spot(latitude: 37.8, longitude: -122.45)

    private func spot(_ north: Double, _ east: Double = 0) -> Spot {
        Spot(latitude: home.latitude + north / 111_195, longitude: home.longitude + east / (111_195 * cos(home.latitude * .pi / 180)))
    }

    func testBadSignalForMinutesDoesNotInventMiles() {
        let start = Date(timeIntervalSince1970: 1_797_600_000)
        var tracker = DriveTracker(started: start)
        for s in 1...600 {
            // From minute 3 to 6 the readings are up to 400 m off, and the phone says so.
            let isLost = (180..<360).contains(s), off = isLost ? Double((s * 137) % 800 - 400) : 0
            tracker.take(Fix(spot: spot(Double(s) * 20, off), time: start + Double(s), accuracy: isLost ? 400 : 6, speed: 20))
        }
        XCTAssertEqual(tracker.meters, 11_980, accuracy: 60)
    }

    func testADriveOverMidnightAndNewYear() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Chicago"))
        calendar.locale = Locale(identifier: "en_US")
        let start = try XCTUnwrap(calendar.date(from: .init(year: 2026, month: 12, day: 31, hour: 23, minute: 50)))
        var tracker = DriveTracker(started: start)
        for s in 1...1200 { tracker.take(Fix(spot: spot(Double(s) * 15), time: start + Double(s), accuracy: 5, speed: 15)) }
        let drive = Drive(tracker, end: start + 1200, color: 0, calendar: calendar)
        XCTAssertEqual(drive.seconds, 1200)
        XCTAssertEqual(drive.name, "Thursday night drive", "named after the day it began")
    }

    /// The clock on the wall jumps an hour in the middle. Time driven must not.
    func testClockChangeAndTimeZoneDoNotChangeTheTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Chicago"))
        let start = try XCTUnwrap(calendar.date(from: .init(year: 2026, month: 3, day: 8, hour: 1, minute: 45)))
        var tracker = DriveTracker(started: start)
        for s in 1...1800 { tracker.take(Fix(spot: spot(0, Double(s) * 25), time: start + Double(s), accuracy: 5, speed: 25)) }
        let drive = Drive(tracker, end: start + 1800, color: 0, calendar: calendar)
        XCTAssertEqual(Clock.hours(drive.seconds), "0:30")
        XCTAssertEqual(calendar.component(.hour, from: drive.end), 3)
    }

    /// Circling the block first: half a mile of road can still be right next to home.
    func testSharingStaysAwayFromHomeEvenAfterCircling() throws {
        var path = [home]
        for lap in 0..<4 {
            _ = lap
            path += [spot(0, 90), spot(90, 90), spot(90, 0), spot(0, 0)]
        }
        path += (1...200).map { spot(Double($0) * 50) }
        let work = try XCTUnwrap(path.last)
        let shared = try XCTUnwrap(Path.hidingEnds(path, by: 804.7))
        XCTAssertGreaterThan(shared.map { home.meters(to: $0) }.min()!, 400)
        XCTAssertGreaterThan(shared.map { work.meters(to: $0) }.min()!, 400)
    }

    func testAnOutAndBackDriveHidesHomeOnBothSides() throws {
        let out = (0...100).map { spot(Double($0) * 60) }
        let shared = try XCTUnwrap(Path.hidingEnds(out + out.reversed(), by: 804.7))
        XCTAssertGreaterThan(shared.map { home.meters(to: $0) }.min()!, 780)
    }

    func testADriveThatOnlyCirclesHomeIsNotShared() {
        let laps = (0..<40).flatMap { _ in [spot(0, 0), spot(0, 100), spot(100, 100), spot(100, 0)] }
        XCTAssertNil(Path.hidingEnds(laps, by: 804.7))
    }

    func testThousandsOfDrivesStayFast() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let drives = (0..<5000).map { Drive(name: "\($0)", start: start + Double($0) * 3600, end: start + Double($0) * 3600 + 900, meters: 5000, path: [home, spot(5000)], color: 0) }
        let began = Date()
        let list = DriveList(drives, isPaid: false)
        XCTAssertEqual(list.drives.filter(list.isGray).count, 4990)
        XCTAssertLessThan(Date().timeIntervalSince(began), 1)
    }

    func testDamagedFilesDoNotTakeTheGoodOnesWithThem() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = try DriveFiles(folder: folder)
        let good = Drive(name: "שלום 🚗 " + String(repeating: "long ", count: 40), start: .init(timeIntervalSince1970: 0), end: .init(timeIntervalSince1970: 60), meters: 900, path: [home, spot(900)], color: 1)
        try files.save(good)
        let folderOfDrives = folder.appendingPathComponent("drives")
        try Data("{\"name\": \"half".utf8).write(to: folderOfDrives.appendingPathComponent("half.json"))
        try Data([0xFF, 0x00, 0xC3, 0x28]).write(to: folderOfDrives.appendingPathComponent("junk.json"))
        try Data([0xFF, 0x00, 0xC3, 0x28]).write(to: folder.appendingPathComponent("current.txt"))
        XCTAssertEqual(files.load(), [good])
        XCTAssertNil(files.readCurrent())
        XCTAssertTrue(FileManager.default.fileExists(atPath: folderOfDrives.appendingPathComponent("half.json").path), "a damaged file is kept, not deleted")
    }

    /// Written by version 1.0. Every later version has to be able to open it.
    func testOpensDrivesSavedByTheFirstVersion() throws {
        let saved = #"{"id":"6F1D2C3B-0000-4000-8000-000000000001","name":"Coast road","needsName":false,"start":788918400,"end":788926440,"meters":95595.5,"line":"_p~iF~ps|U_ulLnnqC","color":2}"#
        let drive = try JSONDecoder().decode(Drive.self, from: Data(saved.utf8))
        XCTAssertEqual(drive.name, "Coast road")
        XCTAssertEqual(drive.path.count, 2)
        XCTAssertEqual(Clock.hours(drive.seconds), "2:14")
    }
}

import Foundation
import XCTest
@testable import DriveCore

/// Everything that saves, opens or says something about the drives, in every state of the plan.
/// Whole drives are compared after reading them back, so a part that gets lost on the way shows.
final class DriveBookTests: XCTestCase {
    private var folder: URL!
    private var box = ""
    private let day = Date(timeIntervalSince1970: 1_797_600_000)
    private let home = Spot(latitude: 37.8, longitude: -122.45)

    /// Nil is the moment before the app has looked at the receipt.
    private var plans: [PlanState?] {
        [nil, PlanState.none, .renews(day), .open(until: day), .paymentFailed(stillOpen: true), .paymentFailed(stillOpen: false), .ended]
    }

    override func setUp() {
        box = "book-\(UUID().uuidString)"
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(box)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
        UserDefaults(suiteName: box)?.removePersistentDomain(forName: box)
    }

    /// Like opening the app: everything comes from the phone.
    private func open() throws -> DriveBook {
        DriveBook(files: try DriveFiles(folder: folder), preferences: Preferences(try XCTUnwrap(UserDefaults(suiteName: box))))
    }

    /// Drive 0 is the oldest.
    private func open(with count: Int) throws -> DriveBook {
        let files = try DriveFiles(folder: folder)
        for index in 0..<count {
            let start = day + Double(index) * 86_400
            try files.save(Drive(name: "Drive \(index)", needsName: true, start: start, end: start + 1800, meters: 9000, path: [home, Spot(latitude: 37.88, longitude: -122.45)], color: index % 3))
        }
        return try open()
    }

    private func id(_ index: Int, _ book: DriveBook) throws -> UUID { try XCTUnwrap(book.drives.first { $0.name == "Drive \(index)" }).id }
    private func sorted(_ book: DriveBook) -> [Drive] { book.drives.sorted { $0.start < $1.start } }

    private func tracker(seconds: Int) -> DriveTracker {
        var tracker = DriveTracker(started: day)
        for s in 1...seconds {
            _ = tracker.take(Fix(spot: Spot(latitude: home.latitude + Double(s) * 20 / 111_195, longitude: home.longitude), time: day + Double(s), accuracy: 5, speed: 20))
        }
        return tracker
    }

    // MARK: Saving

    func testAFinishedDriveIsKeptWhole() throws {
        var book = try open(with: 2)
        let done = tracker(seconds: 300)
        try book.files.beginCurrent(done)
        let drive = try XCTUnwrap(book.finish(done, end: day + 310))
        XCTAssertEqual([drive.start, drive.end], [day, day + 310])
        XCTAssertEqual(drive.meters, done.meters)
        XCTAssertEqual(drive.color, 2, "the third drive gets the third color")
        XCTAssertTrue(drive.needsName)
        XCTAssertNil(drive.hasOwnName)
        XCTAssertNil(book.files.readCurrent())
        XCTAssertEqual(book.drives.count, 3)
        XCTAssertEqual(book.drive(drive.id), drive)
        XCTAssertEqual(try open().drives.count, 3)
        XCTAssertEqual(try open().drive(drive.id), drive)
    }

    func testADriveThatHardlyMovedLeavesNothing() throws {
        var book = try open(with: 1)
        let short = DriveTracker(started: day)
        try book.files.beginCurrent(short)
        XCTAssertNil(try book.finish(short, end: day + 60))
        XCTAssertNil(book.files.readCurrent())
        XCTAssertEqual(try open().drives.count, 1)
    }

    func testAFullPhoneKeepsTheRecording() throws {
        var book = try open(with: 0)
        let done = tracker(seconds: 300)
        try book.files.beginCurrent(done)
        try FileManager.default.removeItem(at: folder.appendingPathComponent("drives"))
        XCTAssertThrowsError(try book.finish(done, end: day + 300))
        XCTAssertTrue(book.drives.isEmpty)
        XCTAssertNotNil(book.files.readCurrent())
    }

    func testRenamingChangesTheNameAndNothingElse() throws {
        var book = try open(with: 3)
        var expected = sorted(book)
        try book.rename(expected[1].id, to: "  Coast road \n")
        expected[1].name = "Coast road"
        expected[1].needsName = false
        expected[1].hasOwnName = true
        XCTAssertEqual(sorted(book), expected)
        XCTAssertEqual(sorted(try open()), expected, "still so after closing the app")
        try book.rename(expected[1].id, to: "   ")
        try book.rename(UUID(), to: "Nowhere")
        XCTAssertEqual(sorted(try open()), expected)
        try book.rename(expected[1].id, to: String(repeating: "a", count: 41))
        XCTAssertEqual(try open().drive(expected[1].id)?.name.count, 40)
    }

    func testANameThatWasLookedUpIsNotTheirOwn() throws {
        var book = try open(with: 7)
        XCTAssertEqual(book.waitingForNames.map(\.name), (2...6).reversed().map { "Drive \($0)" }, "the newest five")
        var expected = sorted(book)
        try book.suggest("Sausalito loop", for: expected[6].id)
        expected[6].name = "Sausalito loop"
        expected[6].needsName = false
        XCTAssertEqual(sorted(book), expected)
        XCTAssertEqual(sorted(try open()), expected)
        XCTAssertEqual(book.waitingForNames.first?.name, "Drive 5")
        // The person was quicker than the internet.
        try book.rename(expected[5].id, to: "Mine")
        try book.suggest("Sausalito", for: expected[5].id)
        XCTAssertEqual(try open().drive(expected[5].id)?.name, "Mine")
        XCTAssertEqual(try open().drive(expected[5].id)?.hasOwnName, true)
    }

    func testDeletingTakesOneDrive() throws {
        var book = try open(with: 3)
        let expected = sorted(book)
        try book.delete(expected[1].id, plan: PlanState.none)
        XCTAssertEqual(sorted(book), [expected[0], expected[2]])
        XCTAssertEqual(sorted(try open()), [expected[0], expected[2]])
    }

    func testTidyingUpDoesNotBringTheNoteBack() throws {
        var book = try open(with: 13)
        try book.delete(id(1, book), plan: PlanState.none)
        XCTAssertEqual(book.preferences.knownGray, "", "not told yet, so the note still comes")
        book.close(try XCTUnwrap(book.card(PlanState.none, justPaid: false)), plan: PlanState.none)
        XCTAssertEqual(book.preferences.knownGray, try id(2, book).uuidString)
        try book.delete(id(2, book), plan: PlanState.none)
        XCTAssertEqual(book.preferences.knownGray, try id(0, book).uuidString)
        try book.delete(id(0, book), plan: PlanState.none)
        XCTAssertEqual(book.preferences.knownGray, "")
    }

    /// With several left, the newest gray one is the one they know.
    func testTidyingUpWithMoreGrayDrives() throws {
        var book = try open(with: 14)
        book.close(try XCTUnwrap(book.card(PlanState.none, justPaid: false)), plan: PlanState.none)
        XCTAssertEqual(book.preferences.knownGray, try id(3, book).uuidString)
        try book.delete(id(3, book), plan: PlanState.none)
        XCTAssertEqual(book.preferences.knownGray, try id(2, book).uuidString)
    }

    func testTheFourthDriveGetsTheFirstColorAgain() throws {
        var book = try open(with: 3)
        XCTAssertEqual(try book.finish(tracker(seconds: 60), end: day + 60)?.color, 0)
    }

    func testDeletingEverythingStartsOver() throws {
        var book = try open(with: 3)
        book.preferences.lookedAround = true
        try book.deleteEverything()
        XCTAssertTrue(book.drives.isEmpty)
        XCTAssertTrue(try open().drives.isEmpty)
        XCTAssertFalse(try open().preferences.lookedAround, "the first screen comes back")
    }

    // MARK: What the plan opens

    func testTheExportHoldsEveryDriveWhateverThePlan() throws {
        let book = try open(with: 12)
        XCTAssertEqual(book.list(PlanState.none).gray.count, 2)
        for hadPlan in [false, true] {
            book.preferences.hadPlan = hadPlan
            let file = try XCTUnwrap(book.export(to: folder))
            XCTAssertEqual(file.lastPathComponent, "Roadquilt drives.gpx")
            let words = try String(contentsOf: file, encoding: .utf8)
            XCTAssertEqual(words.components(separatedBy: "<trk>").count - 1, 12)
            for index in 0..<12 { XCTAssertTrue(words.contains("<name>Drive \(index)</name>"), "Drive \(index)") }
        }
        XCTAssertNil(book.export(to: folder.appendingPathComponent("not there")))
    }

    func testThereIsNothingToExportBeforeTheFirstDrive() throws { XCTAssertNil(try open(with: 0).export(to: folder)) }

    /// Plan, drives that are gray, where a tap on a gray drive leads, and what Restore says.
    func testEveryStateOfThePlan() throws {
        let book = try open(with: 12), new = try id(11, book), old = try id(0, book)
        let runs = "Your plan is running. Your older drives are open.", none = "No running plan was found for this Apple Account."
        let expected: [(gray: Int, door: DriveBook.Door, restore: String?)] = [
            (2, .price, nil), (2, .price, none), (0, .open, runs), (0, .open, runs), (0, .open, runs), (2, .managePlan, none), (2, .price, none),
        ]
        XCTAssertEqual(plans.count, expected.count)
        for (plan, right) in zip(plans, expected) {
            let state = "\(String(describing: plan))"
            XCTAssertEqual(book.list(plan).gray.count, right.gray, state)
            XCTAssertEqual(book.list(plan).drives.count, 12, state)
            XCTAssertEqual(book.door(to: old, plan: plan), right.door, state)
            XCTAssertEqual(book.door(to: new, plan: plan), .open, state)
            XCTAssertNil(book.door(to: UUID(), plan: plan), state)
            XCTAssertEqual(plan?.restoreNote, right.restore, state)
        }
        // Someone who had the plan last time sees no gray before the app has looked.
        book.preferences.hadPlan = true
        XCTAssertEqual(book.list(nil).gray.count, 0)
        XCTAssertEqual(book.door(to: old, plan: nil), .open)
    }

    func testAPlanIsRememberedAndItsEndIsSaidOnce() throws {
        for (plan, isRemembered) in zip(plans, [false, false, true, true, true, false, false]) {
            let book = try open(with: 0)
            book.preferences.hadPlan = false
            book.note(plan)
            XCTAssertEqual(try open().preferences.hadPlan, isRemembered, "\(String(describing: plan))")
        }
        let book = try open(with: 12)
        book.preferences.closedLockScreenTip = true
        XCTAssertFalse(book.hasJustEnded(.ended), "never had it on this phone")
        book.note(.renews(day))
        XCTAssertEqual(plans.map(book.hasJustEnded), [false, false, false, false, false, false, true])
        let card = try XCTUnwrap(book.card(.ended, justPaid: false))
        XCTAssertEqual(card, .planEnded(hasGray: true))
        book.close(card, plan: .ended)
        XCTAssertFalse(try open().hasJustEnded(.ended))
    }

    func testEachCardShowsAndStaysAway() throws {
        let book = try open(with: 12)
        XCTAssertEqual(book.card(.renews(day), justPaid: true), .planRuns(drives: 12))
        XCTAssertEqual(book.card(.paymentFailed(stillOpen: false), justPaid: false), .paymentFailed)
        book.close(.paymentFailed, plan: .paymentFailed(stillOpen: false))
        XCTAssertEqual(book.card(.paymentFailed(stillOpen: false), justPaid: false), .paymentFailed, "until it is fixed")
        let gray = try XCTUnwrap(book.card(PlanState.none, justPaid: false))
        XCTAssertEqual(gray, .gray(count: 2, newest: "Drive 1"))
        book.close(gray, plan: PlanState.none)
        XCTAssertEqual(try open().card(PlanState.none, justPaid: false), .lockScreen)
        book.close(.lockScreen, plan: PlanState.none)
        XCTAssertNil(try open().card(PlanState.none, justPaid: false))
    }

    // MARK: Moments

    func testThePriceScreenOpensByItselfOnlyOnceAndNotForSomeoneWithAPlan() throws {
        let book = try open(with: 1), drive = book.drives[0]
        func isNow(_ plan: PlanState?, hasPrice: Bool = true, isRecording: Bool = false, after: TimeInterval = 200) -> Bool {
            book.isPriceMoment(after: drive.id, plan: plan, hasPrice: hasPrice, isRecording: isRecording, now: drive.end + after)
        }
        XCTAssertEqual(plans.map { isNow($0) }, [false, true, false, false, false, false, false])
        XCTAssertFalse(isNow(PlanState.none, hasPrice: false))
        XCTAssertFalse(isNow(PlanState.none, isRecording: true))
        XCTAssertFalse(isNow(PlanState.none, after: 100))
        XCTAssertFalse(book.isPriceMoment(after: UUID(), plan: PlanState.none, hasPrice: true, isRecording: false, now: drive.end + 200))
        book.preferences.hadPlan = true
        XCTAssertFalse(isNow(PlanState.none))
        book.preferences.hadPlan = false
        book.preferences.sawPrice = true
        XCTAssertFalse(isNow(PlanState.none))
    }

    func testTheRatingQuestionComesAfterFiveDrives() throws {
        XCTAssertEqual(try (1...6).map { try openFresh(with: $0).isRatingMoment }, [false, false, false, false, true, false])
        XCTAssertTrue(try openFresh(with: 25).isRatingMoment)
        XCTAssertTrue(try openFresh(with: 100).isRatingMoment)
    }

    private func openFresh(with count: Int) throws -> DriveBook {
        try? FileManager.default.removeItem(at: folder)
        return try open(with: count)
    }

    // MARK: Totals on posters, the sign and the map

    /// A drive too short to draw still counts everywhere.
    func testAShortDriveCountsOnThePosterTheMapAndTheSign() throws {
        func drive(_ name: String, _ meters: Double, day: Int) -> Drive {
            let start = Month(year: 2026, month: 12).first + Double(day) * 86_400
            return Drive(name: name, start: start, end: start + 600, meters: meters, path: [home, Spot(latitude: home.latitude + meters / 111_195, longitude: home.longitude)], color: 0)
        }
        let drives = [drive("Shop", 1000, day: 1), drive("Coast", 20_000, day: 2)]
        let month = try XCTUnwrap(RoadMonth.all(drives).first)
        for hides in [true, false] {
            let poster = PosterContent(month, distance: .kilometers, hidesEnds: hides)
            XCTAssertEqual(poster.roads.map(\.drive.name), hides ? ["Coast"] : ["Shop", "Coast"])
            XCTAssertEqual([poster.total, poster.count, poster.name, poster.year], ["21.0 km", "2 drives", "December", "2026"])
            if hides { XCTAssertGreaterThan(home.meters(to: poster.roads[0].path[0]), 795, "never draws the way home") }
        }
        XCTAssertEqual(PosterContent(month, distance: .miles, hidesEnds: true).total, "13.0 miles")
        let one = PosterContent(try XCTUnwrap(RoadMonth.all([drives[0]]).first), distance: .kilometers, hidesEnds: true)
        XCTAssertEqual([one.count, one.total], ["1 drive", "1.0 km"])
        XCTAssertTrue(one.roads.isEmpty)
        let list = DriveList(drives, isPaid: false)
        XCTAssertEqual(list.meters, 21_000)
        XCTAssertEqual(Drive.count(list.drives.count), "2 drives")
        XCTAssertEqual(SignPlace.farthest(drives).map(\.driveName), ["Coast", "Shop"])
    }

    /// Apple is silent when a month runs out, so the app has to know when to look.
    func testWhenToLookAgain() {
        let end = Date.now + 100
        XCTAssertEqual(PlanState.open(until: end).nextLook(extraDaysEnd: nil), end + 1)
        XCTAssertEqual(PlanState.renews(end).nextLook(extraDaysEnd: nil), end + 60, "the next month can come a little late")
        XCTAssertEqual(PlanState.paymentFailed(stillOpen: true).nextLook(extraDaysEnd: end), end + 1)
        for plan in [PlanState.paymentFailed(stillOpen: true), .paymentFailed(stillOpen: false), .ended, .none] {
            XCTAssertNil(plan.nextLook(extraDaysEnd: nil))
        }
    }
}

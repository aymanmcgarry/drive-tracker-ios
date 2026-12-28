import Foundation
import XCTest
@testable import DriveCore

/// What the screens say and remember, in every state. A walk through the app only passes a few of them.
final class ScreenWordsTests: XCTestCase {
    private let us = Locale(identifier: "en_US"), chicago = TimeZone(identifier: "America/Chicago")!
    private let home = Spot(latitude: 37.8, longitude: -122.45)

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        Month.calendar(chicago).date(from: .init(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    /// North in a straight line, a point every 100 m.
    private func road(_ meters: Int) -> [Spot] {
        stride(from: 0, through: meters, by: 100).map { Spot(latitude: home.latitude + Double($0) / 111_195, longitude: home.longitude) }
    }

    private func list(_ count: Int, paid: Bool = false) -> DriveList {
        DriveList((0..<count).map { Drive(name: "Drive \($0)", start: date(2026, 1, 1) + Double($0) * 86_400, end: date(2026, 1, 1, 13) + Double($0) * 86_400, meters: 1000, path: road(1000), color: 0) }, isPaid: paid)
    }

    // MARK: One drive and one month

    func testWhatIsSaidUnderPictures() {
        let drive = Drive(name: "Mount Tamalpais", start: date(2026, 12, 17), end: date(2026, 12, 17, 12, 38), meters: 17_220, path: road(1000), color: 0)
        XCTAssertEqual(drive.summary(.miles), "10.7 miles, 38 minutes")
        XCTAssertEqual(drive.summary(.kilometers), "17.2 km, 38 minutes")
        var tracker = DriveTracker(started: date(2026, 12, 17))
        for (index, spot) in road(3000).enumerated() { tracker.take(Fix(spot: spot, time: tracker.started + Double(index) * 10, accuracy: 5)) }
        XCTAssertEqual(tracker.summary(.kilometers, at: tracker.started + 720), "3.0 km, 12 minutes", "standing still counts while the drive is on")
        let month = RoadMonth(month: Month(year: 2026, month: 12), drives: [drive, drive])
        XCTAssertEqual(PosterContent(month, distance: .miles, hidesEnds: true).summary, "2 drives, 21.4 miles", "also with nothing left to draw")
    }

    func testAMonthSaysItsYearOnceThatIsOver() {
        let month = Month(year: 2026, month: 12)
        XCTAssertEqual(month.tab(now: date(2026, 1, 2)), month.name)
        XCTAssertEqual(month.tab(now: date(2027, 1, 2)), "\(month.name) 2026")
        XCTAssertEqual(month.name, "December")
    }

    // MARK: The plan

    func testSettingsSayHowThePlanStands() {
        let day = date(2027, 1, 24)
        func note(_ plan: PlanState) -> String { plan.note(locale: us, zone: chicago) }
        XCTAssertEqual(note(.renews(day)), "Renews January 24")
        XCTAssertEqual(note(.open(until: day)), "Open until January 24", "cancelled, so nothing renews")
        XCTAssertEqual(note(.paymentFailed(stillOpen: true)), "Your payment didn’t go through. Tap to fix it.")
        XCTAssertEqual(note(.paymentFailed(stillOpen: false)), "Your payment didn’t go through. Tap to fix it.")
        XCTAssertEqual(note(.ended), "Free opens your latest 10 drives")
        XCTAssertEqual(note(.none), "Free opens your latest 10 drives")
        XCTAssertEqual(PlanState.renews(date(2027, 1, 24, 23, 59)).note(locale: us, zone: chicago), "Renews January 24", "the day where the person is")
    }

    func testWhatIsOpenAndWhatCanBeManaged() {
        let day = date(2027, 1, 24)
        let paid: [(PlanState, isPaid: Bool, isRunning: Bool)] = [
            (.none, false, false), (.renews(day), true, true), (.open(until: day), true, true),
            (.paymentFailed(stillOpen: true), true, true), (.paymentFailed(stillOpen: false), false, true), (.ended, false, false),
        ]
        for (plan, isPaid, isRunning) in paid {
            XCTAssertEqual(plan.isPaid, isPaid, "\(plan)")
            XCTAssertEqual(plan.isRunning, isRunning, "\(plan)")
        }
    }

    func testTheYellowCard() {
        func card(_ count: Int, _ plan: PlanState = .none, paid: Bool = false, justPaid: Bool = false, ended: Bool = false, known: String = "", tip: Bool = true) -> String? {
            MapCard.pick(list(count, paid: paid), plan: plan, justPaid: justPaid, planJustEnded: ended, knownGray: known, closedLockScreenTip: tip)?.words
        }
        XCTAssertEqual(card(21, .renews(.now), paid: true, justPaid: true), "All 21 drives are open")
        XCTAssertEqual(card(0, .renews(.now), paid: true, justPaid: true), "Your plan is running.")
        XCTAssertEqual(card(21, .paymentFailed(stillOpen: false)), "Your payment didn’t go through, so older drives are gray. Tap to fix it.")
        XCTAssertNil(card(21, .paymentFailed(stillOpen: true), paid: true))
        XCTAssertEqual(card(21, .ended, ended: true), "Your plan ended. Older drives are gray again, and still saved.")
        XCTAssertEqual(card(10, .ended, ended: true), "Your plan ended. All your drives are still saved.")
        XCTAssertEqual(card(11), "Drive 0 turned gray. It’s saved, but free opens your latest\u{a0}10.")
        XCTAssertEqual(card(12), "2 older drives are gray. They’re saved, but free opens your latest 10.")
        XCTAssertNil(card(10))
        XCTAssertNil(card(21, .renews(.now), paid: true))
        let twelve = list(12)
        XCTAssertNil(MapCard.pick(twelve, plan: .none, justPaid: false, planJustEnded: false, knownGray: twelve.gray[0].id.uuidString, closedLockScreenTip: true), "told once")
        XCTAssertEqual(card(3, tip: false), "Start with one press. Add the Lock Screen button.")
        XCTAssertNil(card(0, tip: false))
    }

    func testThePriceScreenCountsTheOlderDrives() {
        XCTAssertEqual([list(10).olderTitle, list(11).olderTitle, list(21).olderTitle], ["Every drive, however old", "Your older drive", "Your 11 older drives"])
        XCTAssertEqual(list(10).olderNames, "Free opens your latest 10. The plan opens them all.")
        XCTAssertEqual(list(11).olderNames, "Drive 0")
        XCTAssertEqual(list(13).olderNames, "Drive 2, Drive 1, and Drive 0")
        XCTAssertEqual(list(14).olderNames, "Drive 3, Drive 2 and 2 more")
        XCTAssertEqual(list(21).olderNames, "Drive 10, Drive 9 and 9 more")
        XCTAssertEqual(list(10).promise, "Free always opens your latest 10 drives. Older ones stay saved.")
        XCTAssertEqual(list(11).promise, "Free always opens your latest 10 drives. Your older one stays saved.")
        XCTAssertEqual(list(21).promise, "Free always opens your latest 10 drives. Your 11 older ones stay saved.")
    }

    // MARK: Remembered after the app closes

    func testEveryChoiceIsRemembered() throws {
        let name = "preferences-\(UUID().uuidString)", store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let fresh = Preferences(store), before = kept(fresh)
        fresh.distance = fresh.distance == .miles ? .kilometers : .miles
        fresh.hidesEnds.toggle()
        fresh.lookedAround.toggle()
        fresh.closedLockScreenTip.toggle()
        fresh.knownGray = "a drive"
        fresh.hadPlan.toggle()
        fresh.sawPrice.toggle()
        let changed = kept(fresh), reopened = kept(Preferences(store))
        XCTAssertGreaterThanOrEqual(before.count, 7)
        // Goes through whatever Preferences holds, so a new choice that this test forgets fails here.
        for (choice, value) in before { XCTAssertNotEqual(changed[choice], value, "\(choice) isn't tried here") }
        XCTAssertEqual(reopened, changed)
        // And back again, so a choice can also be undone.
        fresh.hidesEnds.toggle()
        fresh.distance = fresh.distance == .miles ? .kilometers : .miles
        XCTAssertEqual(kept(Preferences(store)), kept(fresh))
    }

    func testHomeIsHiddenUntilThePersonSaysOtherwise() throws {
        let name = "preferences-\(UUID().uuidString)", store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        XCTAssertTrue(Preferences(store).hidesEnds)
    }

    private func kept(_ preferences: Preferences) -> [String: String] {
        Dictionary(uniqueKeysWithValues: Mirror(reflecting: preferences).children.compactMap { child in
            guard let label = child.label, label != "store", !label.contains("$") else { return nil }
            return (label, "\(child.value)")
        })
    }

    func testEveryPartOfADriveIsKept() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = try DriveFiles(folder: folder)
        var drive = Drive(name: "Coast road", needsName: true, start: date(2026, 12, 19, 14), end: date(2026, 12, 19, 16, 14), meters: 95_600, path: road(3000), color: 2)
        drive.hasOwnName = true
        try files.save(drive)
        let back = try XCTUnwrap(files.load().first)
        XCTAssertEqual(back, drive)
        let parts = Dictionary(uniqueKeysWithValues: Mirror(reflecting: back).children.map { ($0.label!, "\($0.value)") })
        XCTAssertEqual(parts.count, 10, "a new part needs a value here")
        XCTAssertEqual([back.name, "\(back.needsName)", "\(back.hasOwnName == true)", "\(back.color)", "\(back.meters)"], ["Coast road", "true", "true", "2", "95600.0"])
        XCTAssertEqual([back.start, back.end], [date(2026, 12, 19, 14), date(2026, 12, 19, 16, 14)])
    }

    // MARK: Times and numbers of a drive

    private var coast: Drive { Drive(name: "Coast road", start: date(2026, 12, 19, 14, 5), end: date(2026, 12, 19, 16, 19), meters: 95_600, path: road(3000), color: 0) }

    func testWhyItEndedSaysWhenItEnded() {
        func note(_ by: SavedBy) -> String { coast.savedNote(by, locale: us, zone: chicago).replacingOccurrences(of: "\u{202f}", with: " ") }
        XCTAssertEqual(note(.parked), "You parked at 4:19 PM, so it ends there.")
        XCTAssertEqual(note(.interrupted), "Recording stopped at 4:19 PM.")
    }

    func testTheNumbersOnAPageOfADrive() {
        func rows(_ distance: Distance, speed: Bool = true) -> [String] { coast.rows(distance, withSpeed: speed).map { "\($0.0) \($0.1)" } }
        XCTAssertEqual(rows(.miles), ["Miles 59.4", "Hours 2:14", "Average mph 27"])
        XCTAssertEqual(rows(.kilometers), ["Kilometers 95.6", "Hours 2:14", "Average km/h 43"])
        XCTAssertEqual(rows(.miles, speed: false), ["Miles 59.4", "Hours 2:14"])
        XCTAssertEqual(coast.day(now: date(2026, 12, 20), locale: us, calendar: Month.calendar(chicago)), "Saturday, December 19")
    }

    /// The day a drive began, also when it ended after midnight and the year changed.
    func testADriveOverNewYearBelongsToTheDayItBegan() {
        let late = Drive(name: "Late", start: date(2026, 12, 31, 23, 50), end: date(2027, 1, 1, 0, 30), meters: 9000, path: road(3000), color: 0)
        XCTAssertEqual(late.day(now: date(2027, 1, 1), locale: us, calendar: Month.calendar(chicago)), "Thursday, December 31, 2026")
        XCTAssertEqual(RoadMonth.all([late], zone: chicago).map(\.month), [Month(year: 2026, month: 12)])
        XCTAssertTrue(late.savedNote(.parked, locale: us, zone: chicago).contains("12:30"))
    }

    func testTheTimeWhileRecording() {
        let tracker = DriveTracker(started: date(2026, 12, 19, 14))
        XCTAssertEqual(tracker.timeWords(at: date(2026, 12, 19, 15, 1)), "1 hour 1 minute")
        XCTAssertEqual(tracker.timeWords(at: date(2026, 12, 19, 13, 59)), "0 minutes", "the clock was set back")
    }

    func testTheExportSaysWhenEachDriveBeganAndEnded() {
        let utc = Drive(name: "Coast", start: Date(timeIntervalSince1970: 1_797_600_000), end: Date(timeIntervalSince1970: 1_797_601_800), meters: 9000, path: road(3000), color: 0)
        XCTAssertTrue(GPX.file([utc]).contains("<desc>2026-12-18T13:20:00Z to 2026-12-18T13:50:00Z</desc>"), GPX.file([utc]))
    }

    // MARK: What leaves the phone

    func testASharedRoadStaysAwayFromHome() throws {
        let hidden = try XCTUnwrap(Drive(name: "Work", start: .now, end: .now, meters: 9000, path: road(9000), color: 0).sharedPath(hidesEnds: true))
        XCTAssertGreaterThan(home.meters(to: hidden[0]), 795)
        XCTAssertGreaterThan(road(9000).last!.meters(to: hidden.last!), 795)
        XCTAssertEqual(coast.sharedPath(hidesEnds: false)?.count, coast.path.count)
        XCTAssertNil(Drive(name: "Shop", start: .now, end: .now, meters: 900, path: road(900), color: 0).sharedPath(hidesEnds: true))
    }
}

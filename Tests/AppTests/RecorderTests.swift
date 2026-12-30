import ActivityKit
import CoreLocation
import XCTest
@testable import Roadquilt

/// The recorder with a made-up clock and made-up GPS readings.
@MainActor
final class RecorderTests: XCTestCase {
    private var folder: URL!
    private var time = Date(timeIntervalSince1970: 1_797_600_000)

    override func setUp() async throws { folder = .temporaryDirectory.appending(path: UUID().uuidString) }
    override func tearDown() async throws { try? FileManager.default.removeItem(at: folder) }

    private func makeModel() throws -> Model {
        let files = try DriveFiles(folder: folder)
        let recorder = Recorder(files: files)
        recorder.now = { [unowned self] in self.time }
        let model = Model(files: files, preferences: Preferences(UserDefaults(suiteName: "tests")!), recorder: recorder)
        model.lookUp = { [unowned self] _ in self.town } // never Apple's servers
        return model
    }

    /// What looking up a name finds. Nothing is like having no internet.
    private var town: String?

    /// Whatever was done, the app shows the same drives after it was closed and opened again, down to the last detail.
    private func checkKept(_ model: Model, line: UInt = #line) throws {
        XCTAssertEqual(try makeModel().list.drives, model.list.drives, line: line)
    }

    private func drive(_ recorder: Recorder, seconds: Int, from: Double = 0) {
        for s in 1...seconds {
            time += 1
            recorder.take(Fix(spot: Spot(latitude: 37.8 + (from + Double(s) * 20) / 111_195, longitude: -122.45), time: time, accuracy: 5, speed: 20))
        }
    }

    func testEndingSavesTheDrive() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 300)
        model.recorder.end()
        let drive = try XCTUnwrap(model.drives.first)
        XCTAssertEqual(drive.meters, 5980, accuracy: 30)
        XCTAssertEqual(drive.seconds, 300, accuracy: 1)
        XCTAssertEqual([drive.start, drive.end], [time - 300, time])
        XCTAssertTrue(drive.needsName)
        XCTAssertNil(drive.hasOwnName)
        XCTAssertEqual(model.saved, .init(id: drive.id, by: .you))
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertNil(model.files.readCurrent())
        XCTAssertEqual(try makeModel().drives, [drive], "still there after closing the app")
    }

    /// Only the average. A top speed would invite people to beat it, so it is not shown and not even kept.
    func testTopSpeedIsNeverShownOrKept() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 300)
        time += 1
        model.recorder.take(Fix(spot: Spot(latitude: 37.8 + 6040 / 111_195, longitude: -122.45), time: time, accuracy: 5, speed: 61.7)) // 138 mph for a second
        model.recorder.end()
        let drive = try XCTUnwrap(model.drives.first)
        XCTAssertEqual(drive.rows(.miles).map(\.0), ["Miles", "Hours", "Average mph"])
        XCTAssertEqual(try XCTUnwrap(Double(drive.rows(.miles)[2].1)), 45, accuracy: 2)
        for file in try FileManager.default.subpathsOfDirectory(atPath: folder.path) {
            let words = (try? String(contentsOf: folder.appending(path: file), encoding: .utf8)) ?? ""
            XCTAssertFalse(words.lowercased().contains("speed") || words.contains("61.7"), "\(file) keeps a speed")
        }
    }

    /// What Apple's Shortcuts app reads: which button has which words. What the buttons do is in testTheShortcuts, in the real app.
    func testTheShortcutsHaveTheRightWords() throws {
        let file = try XCTUnwrap(Bundle.main.url(forResource: "extract", withExtension: "actionsdata", subdirectory: "Metadata.appintents"))
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let buttons = try XCTUnwrap(all["autoShortcuts"] as? [[String: Any]], "\(all.keys)")
        func words(_ intent: String) -> String { "\(buttons.filter { "\($0["actionIdentifier"] ?? "")" == intent })" }
        XCTAssertEqual(buttons.count, 2)
        for part in ["Start a drive", "road.lanes"] { XCTAssertTrue(words("StartDriveIntent").contains(part), words("StartDriveIntent")) }
        for part in ["End drive", "End my drive in", "flag.checkered"] { XCTAssertTrue(words("EndDriveIntent").contains(part), words("EndDriveIntent")) }
        XCTAssertTrue(StartDriveIntent.openAppWhenRun, "a drive can only begin with the app open")
    }

    /// The customer's own folder, not one of a test: a place the iPhone never cleans up and that is in the backup.
    func testTheRealAppKeepsDrivesForGood() throws {
        let folder = Model.make().files.folder
        XCTAssertTrue(folder.path.contains("/Library/Application Support/"), folder.path)
        XCTAssertNotEqual(try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
    }

    /// The readings as the iPhone hands them over, with their place, time, accuracy and speed.
    func testReadingsFromTheIPhone() async throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        func hand(_ meters: Double, accuracy: Double = 5, speed: Double = 20) async throws {
            time += 1
            let place = CLLocationCoordinate2D(latitude: 37.8 + meters / 111_195, longitude: -122.45)
            model.recorder.locationManager(CLLocationManager(), didUpdateLocations: [CLLocation(coordinate: place, altitude: 0, horizontalAccuracy: accuracy, verticalAccuracy: 5, course: 0, speed: speed, timestamp: time)])
            try await Task.sleep(for: .milliseconds(20))
        }
        func meters() throws -> Double { try XCTUnwrap(model.recorder.tracker).meters }
        for step in 1...10 { try await hand(Double(step) * 20) }
        XCTAssertEqual(try meters(), 180, accuracy: 2)
        XCTAssertEqual(model.recorder.tracker?.lastTime, time)
        XCTAssertEqual(try XCTUnwrap(model.recorder.tracker?.points.last?.spot.longitude), -122.45, accuracy: 0.0001)
        try await hand(260, accuracy: 400)
        XCTAssertEqual(try meters(), 180, accuracy: 2, "too rough to believe")
        try await hand(260, speed: 0.2)
        XCTAssertEqual(try meters(), 180, accuracy: 2, "the car stands still, so the place only wobbles")
        try await hand(260, speed: -1)
        XCTAssertEqual(try meters(), 240, accuracy: 2, "the iPhone doesn't know the speed, but the car moved")
    }

    /// The best GPS while a drive is on, also with the phone locked, and nothing after it.
    func testHowTheRecorderListens() throws {
        let model = try makeModel(), manager = model.recorder.manager
        XCTAssertEqual(manager.desiredAccuracy, kCLLocationAccuracyBest)
        XCTAssertEqual(manager.distanceFilter, kCLDistanceFilterNone)
        XCTAssertEqual(manager.activityType, .automotiveNavigation)
        XCTAssertFalse(manager.allowsBackgroundLocationUpdates)
        XCTAssertLessThanOrEqual(model.recorder.tick, 60)
        model.recorder.problem = .notPrecise
        model.recorder.carryOn(DriveTracker(started: time))
        XCTAssertTrue(manager.allowsBackgroundLocationUpdates)
        XCTAssertTrue(manager.showsBackgroundLocationIndicator, "the person can see that it listens")
        XCTAssertNil(model.recorder.problem)
        model.recorder.end()
        XCTAssertFalse(manager.allowsBackgroundLocationUpdates)
    }

    func testForgettingToEndSavesItAndKeepGoingCarriesOn() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 300)
        let parked = time
        time += 19 * 60
        model.recorder.checkParked()
        XCTAssertTrue(model.recorder.isRecording)
        time += 2 * 60
        model.recorder.checkParked()
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertEqual(model.saved?.by, .parked)
        XCTAssertEqual(model.drives.first?.end, parked)

        model.keepGoing()
        XCTAssertTrue(model.drives.isEmpty)
        model.recorder.checkParked()
        XCTAssertTrue(model.recorder.isRecording, "with twenty fresh minutes")
        XCTAssertFalse(model.canKeepGoing)
        drive(model.recorder, seconds: 300, from: 6000)
        model.recorder.end()
        XCTAssertEqual(model.drives.count, 1)
        XCTAssertEqual(try XCTUnwrap(model.drives.first).meters, 11_980, accuracy: 40)
        XCTAssertEqual(model.drives.first?.start, parked - 300, "still the same drive")
        try checkKept(model)
    }

    func testADeadBatteryLosesNothing() throws {
        var model: Model? = try makeModel()
        model?.recorder.carryOn(DriveTracker(started: time))
        drive(model!.recorder, seconds: 300)
        let last = time
        model = nil
        time += 3 * 3600
        let after = try makeModel()
        XCTAssertEqual(after.saved?.by, .interrupted)
        XCTAssertEqual(after.drives.first?.end, last)
        XCTAssertEqual(try XCTUnwrap(after.drives.first).meters, 5980, accuracy: 30)
    }

    func testStartingAndStoppingAtHomeSavesNothing() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        time += 21 * 60
        model.recorder.checkParked()
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertTrue(model.drives.isEmpty)
        XCTAssertNil(model.saved)
    }

    func testRenamingAndDeleting() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 60)
        model.recorder.end()
        var expected = try XCTUnwrap(model.drives.first)
        let id = expected.id
        model.rename(id, to: "   ")
        XCTAssertEqual(model.drives, [expected])
        model.rename(id, to: "  Coast road ")
        expected.name = "Coast road"
        expected.needsName = false
        expected.hasOwnName = true // so the road sign says Coast road too
        XCTAssertEqual(model.drives, [expected])
        try checkKept(model)
        XCTAssertEqual(SignPlace.farthest(try makeModel().drives).map(\.ownName), ["Coast road"])
        model.delete(id)
        XCTAssertTrue(model.drives.isEmpty)
        try checkKept(model)
    }

    /// The drive gets the towns it passed, but a name the person typed stays.
    func testNamesAreLookedUpLater() async throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 60)
        model.recorder.end()
        var expected = try XCTUnwrap(model.drives.first)
        try await Task.sleep(for: .seconds(0.2)) // the first try, without internet
        XCTAssertEqual(model.drives, [expected])
        town = "Sausalito loop"
        await model.nameDrives()
        expected.name = "Sausalito loop"
        expected.needsName = false
        XCTAssertEqual(model.drives, [expected], "and not kept as the person's own name")
        try checkKept(model)
        model.rename(expected.id, to: "Mine")
        town = "Tiburon"
        await model.nameDrives()
        XCTAssertEqual(model.drives.first?.name, "Mine")
    }

    func testDeletingEverythingLeavesNothing() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 60)
        model.recorder.end()
        model.preferences.lookedAround = true
        model.deleteEverything()
        XCTAssertTrue(model.drives.isEmpty)
        XCTAssertNil(model.saved)
        XCTAssertNil(model.export())
        XCTAssertFalse(model.preferences.lookedAround)
        try checkKept(model)
    }

    func testTheRatingQuestionComesAfterFiveDrives() throws {
        let model = try makeModel()
        var asked: [Bool] = []
        model.preferences.sawPrice = false
        for _ in 1...6 {
            time += 3600
            model.recorder.carryOn(DriveTracker(started: time))
            drive(model.recorder, seconds: 60)
            model.recorder.end()
            XCTAssertNotNil(model.saved)
            asked.append(model.doneLooking())
            XCTAssertNil(model.saved, "the page closes either way")
        }
        XCTAssertEqual(asked, [false, false, false, false, true, false])
    }

    /// A parked phone may send nothing at all, so a clock of its own has to notice.
    func testTheClockEndsAParkedDrive() async throws {
        let model = try makeModel()
        model.recorder.tick = 0.1
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 300)
        let parked = time
        time += 21 * 60
        let limit = Date.now + 5
        while model.recorder.isRecording, Date.now < limit { try await Task.sleep(for: .seconds(0.1)) }
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertEqual(model.saved?.by, .parked)
        XCTAssertEqual(model.drives.first?.end, parked)
    }

    /// Or it sends the same place again and again.
    func testAReadingFromTheParkedCarEndsTheDrive() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 300)
        time += 21 * 60
        model.recorder.take(Fix(spot: Spot(latitude: 37.8 + 6000 / 111_195, longitude: -122.45), time: time, accuracy: 5, speed: 0))
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertEqual(model.drives.count, 1)
    }

    func testStoppingWithoutSavingLeavesNothing() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 3)
        model.recorder.throwAway()
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertNil(model.files.readCurrent())
        XCTAssertFalse(try makeModel().recorder.isRecording)
    }

    /// The card on the Lock Screen comes with the drive, counts along and goes with it.
    func testTheLockScreenCountsAlong() async throws {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { throw XCTSkip("Live Activities are off on this simulator") }
        func wait(_ isRight: () -> Bool) async throws {
            let limit = Date.now + 10
            while !isRight(), Date.now < limit { try await Task.sleep(for: .seconds(0.2)) }
        }
        var cards: [Activity<DriveActivity>] { Activity<DriveActivity>.activities.filter { $0.activityState == .active } }
        let model = try makeModel()
        try await wait { cards.isEmpty }
        model.recorder.carryOn(DriveTracker(started: time))
        try await wait { !cards.isEmpty }
        XCTAssertEqual(cards.map(\.attributes.started), [time])
        drive(model.recorder, seconds: 300)
        let miles = model.preferences.distance.number(try XCTUnwrap(model.recorder.tracker).meters)
        try await wait { cards.first?.content.state.number == miles }
        XCTAssertEqual(cards.first?.content.state.number, miles)
        XCTAssertEqual(cards.first?.content.state.words, miles + " miles")
        let shape = try XCTUnwrap(cards.first).content.state.shape
        XCTAssertEqual(shape.count, 60, "thirty points of the road")
        XCTAssertEqual([shape[1], shape[59]], [1, 0], "from the south to the north")
        model.recorder.end()
        try await wait { cards.isEmpty }
        XCTAssertTrue(cards.isEmpty)
        model.preferences.distance = .kilometers
        defer { model.preferences.distance = .miles }
        model.recorder.carryOn(DriveTracker(started: time))
        try await wait { !cards.isEmpty }
        XCTAssertEqual(cards.map(\.content.state.words), ["0.0 km"], "what the person picked in Settings")
        model.recorder.throwAway()
        try await wait { cards.isEmpty }
        // One that was left behind when the app was closed in the middle of a drive. The next launch takes it away.
        _ = try Activity.request(attributes: DriveActivity(started: time), content: .init(state: .init(number: "1.0", word: "miles", shape: []), staleDate: nil))
        try await wait { !cards.isEmpty }
        XCTAssertEqual(cards.count, 1)
        _ = try makeModel()
        try await wait { cards.isEmpty }
        XCTAssertTrue(cards.isEmpty)
    }

    func testSwitchingLocationOffMidDriveSavesWhatThereIs() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 300)
        let last = time
        time += 60
        model.recorder.endIfForbidden(.denied)
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertEqual(model.recorder.problem, .off)
        XCTAssertEqual(model.drives.first?.end, last)
        XCTAssertEqual(model.saved?.by, .interrupted)
    }

    func testSwitchingPreciseLocationOffMidDriveSavesWhatThereIs() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 300)
        model.recorder.endIfForbidden(.authorizedWhenInUse, isPrecise: false)
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertEqual(model.recorder.problem, .notPrecise)
        XCTAssertEqual(model.drives.count, 1)
    }

    /// A full phone can't save. The drive waits, a new start doesn't write over it, and it is saved once there is room.
    func testAFullPhoneLosesNothing() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 300)
        let place = folder.appending(path: "drives"), hidden = folder.appending(path: "hidden")
        try FileManager.default.moveItem(at: place, to: hidden) // now saving fails, like on a full phone
        model.recorder.end()
        XCTAssertNotNil(model.trouble)
        XCTAssertTrue(model.drives.isEmpty)
        time += 3600
        model.recorder.start()
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertNotNil(model.files.readCurrent())
        try FileManager.default.moveItem(at: hidden, to: place)
        model.recorder.start()
        XCTAssertEqual(try XCTUnwrap(model.drives.first).meters, 5980, accuracy: 30)
        XCTAssertNil(model.files.readCurrent())
    }

    func testStrangeNames() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 60)
        model.recorder.end()
        let id = try XCTUnwrap(model.drives.first?.id)
        for name in ["🚗🌉", "رحلة إلى البحر", "<b>&\"quotes\"</b>"] {
            model.rename(id, to: name)
            XCTAssertEqual(try makeModel().drive(id)?.name, name)
        }
        model.rename(id, to: String(repeating: "long ", count: 200))
        XCTAssertLessThanOrEqual(try XCTUnwrap(model.drive(id)?.name.count), 40)
    }

    func testEndingTwiceSavesOnce() throws {
        let model = try makeModel()
        model.recorder.carryOn(DriveTracker(started: time))
        drive(model.recorder, seconds: 60)
        model.recorder.end()
        model.recorder.end()
        XCTAssertEqual(model.drives.count, 1)
    }

    /// Several drives a day for years.
    func testThreeThousandDrivesOpenQuickly() throws {
        let files = try DriveFiles(folder: folder)
        let path = (0..<400).map { Spot(latitude: 37.8 + Double($0) * 0.0004, longitude: -122.45 + sin(Double($0) / 7) * 0.003) }
        for index in 0..<3000 {
            let start = time - Double(index) * 21_600
            try files.save(Drive(name: "Drive \(index)", start: start, end: start + 1800, meters: 20_000, path: path, color: index % 3))
        }
        // The quickest of three, in time the phone really worked on it. GitHub's Mac does a lot else at the same time, and that isn't the app being slow.
        var took = Double.infinity
        for _ in 1...3 {
            let began = clock()
            let model = try makeModel()
            let list = model.list
            let lines = RoadMap.Line.all(list)
            XCTAssertEqual(lines.count, 3000)
            took = min(took, Double(clock() - began) / Double(CLOCKS_PER_SEC))
        }
        print("measured \(took) seconds for 3000 drives")
        XCTAssertLessThan(took, 3) // 1.9 to 2.8 on GitHub's busy Macs
    }
}

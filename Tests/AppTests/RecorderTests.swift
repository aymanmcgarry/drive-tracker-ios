import XCTest
@testable import Roadprint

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
        return Model(files: files, preferences: Preferences(UserDefaults(suiteName: "tests")!), recorder: recorder)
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
        XCTAssertEqual(model.saved, .init(id: drive.id, by: .you))
        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertNil(model.files.readCurrent())
        XCTAssertEqual(try makeModel().drives, [drive], "still there after closing the app")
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
        XCTAssertTrue(model.recorder.isRecording)
        drive(model.recorder, seconds: 300, from: 6000)
        model.recorder.end()
        XCTAssertEqual(model.drives.count, 1)
        XCTAssertEqual(try XCTUnwrap(model.drives.first).meters, 11_980, accuracy: 40)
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
        let id = try XCTUnwrap(model.drives.first?.id)
        model.rename(id, to: "   ")
        XCTAssertNotEqual(model.drive(id)?.name, "")
        model.rename(id, to: "  Coast road ")
        XCTAssertEqual(model.drive(id)?.name, "Coast road")
        XCTAssertEqual(model.drive(id)?.needsName, false)
        model.delete(id)
        XCTAssertTrue(try makeModel().drives.isEmpty)
    }
}

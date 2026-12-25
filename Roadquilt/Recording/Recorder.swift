import CoreLocation
import Observation
import UIKit

/// Listens to the GPS while a drive is on, also with the phone locked, and hands over the finished drive.
@MainActor
@Observable
final class Recorder: NSObject {
    enum Problem: Equatable { case off, notPrecise }

    private(set) var tracker: DriveTracker?
    var problem: Problem?
    var got = 0
    var errors = 0
    let plain = PlainProbe()
    var live2 = 0
    var isRecording: Bool { tracker != nil }

    @ObservationIgnored var onFinish: (DriveTracker, Date, Model.SavedBy) -> Void = { _, _, _ in }
    @ObservationIgnored var distance: () -> Distance = { .miles }
    @ObservationIgnored var now: () -> Date = { Date() }

    @ObservationIgnored private let files: DriveFiles
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let live = LiveMiles()
    @ObservationIgnored private var wantsToStart = false
    @ObservationIgnored private var clock: Timer?

    /// The screen before the iPhone's own question about location.
    private(set) var isExplaining = false

    init(files: DriveFiles) {
        self.files = files
        super.init()
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // Every reading. Apple's advice for recording with the phone locked is to set no distance. DriveTracker skips the small steps.
        manager.distanceFilter = kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
    }

    // MARK: Start and end

    /// Explains location the first time, then starts.
    func start() {
        guard !isRecording else { return }
        // A drive that couldn't be saved, because the phone was full, comes first. Starting would write over it.
        if files.readCurrent() != nil { return recover() }
        if manager.authorizationStatus == .notDetermined { return isExplaining = true }
        wantsToStart = true
        proceed()
    }

    /// The person read why location is needed, so now the iPhone may ask.
    func ask() {
        wantsToStart = true
        manager.requestWhenInUseAuthorization()
    }

    private func proceed() {
        guard wantsToStart else { return }
        let status = manager.authorizationStatus
        guard status != .notDetermined else { return }
        isExplaining = false
        switch status {
        case .denied, .restricted: stopAsking(.off)
        default:
            if manager.accuracyAuthorization == .fullAccuracy { return begin(DriveTracker(started: now())) }
            manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "Draw") { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.wantsToStart else { return }
                    if self.manager.accuracyAuthorization == .fullAccuracy { self.begin(DriveTracker(started: self.now())) } else { self.stopAsking(.notPrecise) }
                }
            }
        }
    }

    private func stopAsking(_ problem: Problem) {
        wantsToStart = false
        self.problem = problem
    }

    private func begin(_ tracker: DriveTracker) {
        wantsToStart = false
        problem = nil
        self.tracker = tracker
        try? files.beginCurrent(tracker)
        listen()
        live.begin(tracker, distance())
    }

    private func listen() {
        // Only allowed with the location background mode, which the app declares.
        let words = CommandLine.arguments
        if words.contains("-simple") { manager.activityType = .other; manager.pausesLocationUpdatesAutomatically = true } else {
            manager.allowsBackgroundLocationUpdates = true
            manager.showsBackgroundLocationIndicator = true
        }
        if words.contains("-plain") { plain.go() }
        if words.contains("-live") { Task { for try await _ in CLLocationUpdate.liveUpdates() { self.live2 += 1 } } }
        manager.startUpdatingLocation()
        clock?.invalidate()
        clock = .scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkParked() }
        }
    }

    func end() {
        guard let tracker else { return }
        // Someone who ends the drive a while after parking shouldn't have that time counted.
        let sat = now().timeIntervalSince(tracker.lastTime)
        finish(tracker, end: sat < DriveTracker.parkingTime ? now() : tracker.lastTime, by: .you)
    }

    func throwAway() {
        stop()
        files.dropCurrent()
    }

    func checkParked() {
        guard let tracker, tracker.hasParked(at: now()) else { return }
        let ended = tracker.endedWhereParked()
        finish(ended, end: ended.lastTime, by: .parked)
    }

    /// Location, or its precise setting, was switched off during a drive. Nothing more can be drawn, so what there is gets saved.
    func endIfForbidden(_ status: CLAuthorizationStatus, isPrecise: Bool = true) {
        guard let tracker else { return }
        let isOff = status == .denied || status == .restricted
        guard isOff || !isPrecise else { return }
        problem = isOff ? .off : .notPrecise
        finish(tracker, end: tracker.lastTime, by: .interrupted)
    }

    private func finish(_ tracker: DriveTracker, end: Date, by: Model.SavedBy) {
        stop()
        onFinish(tracker, end, by)
    }

    private func stop() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        clock?.invalidate()
        clock = nil
        tracker = nil
        live.end()
    }

    // MARK: Carrying on

    /// Says no when the phone is too full to write the drive down.
    @discardableResult
    func carryOn(_ old: DriveTracker) -> Bool {
        let tracker = DriveTracker(started: old.started, points: old.points, now: now())
        guard (try? files.beginCurrent(tracker)) != nil else { return false }
        begin(tracker)
        return true
    }

    /// After a crash or an empty battery: carry on if it was just now, otherwise save what there is.
    func recover() {
        guard let old = files.readCurrent() else { return live.clearLeftovers() }
        let tracker = DriveTracker(started: old.started, points: old.points)
        let allowed = [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus)
        if allowed, !tracker.hasParked(at: now()) {
            live.clearLeftovers()
            begin(tracker)
        } else {
            live.clearLeftovers()
            let ended = tracker.endedWhereParked()
            onFinish(ended, ended.lastTime, .interrupted)
        }
    }

    func take(_ fix: Fix) {
        guard var tracker else { return }
        guard let point = tracker.take(fix) else { return checkParked() }
        self.tracker = tracker
        try? files.addToCurrent(point)
        live.update(tracker, distance())
        checkParked()
    }
}

extension Recorder: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            if [.authorizedWhenInUse, .authorizedAlways].contains(self.manager.authorizationStatus), self.problem == .off { self.problem = nil }
            if self.manager.authorizationStatus != .notDetermined { self.proceed() }
            self.endIfForbidden(self.manager.authorizationStatus, isPrecise: self.manager.accuracyAuthorization == .fullAccuracy)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let fixes = locations.map {
            Fix(spot: Spot(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude), time: $0.timestamp,
                accuracy: $0.horizontalAccuracy, speed: $0.speed >= 0 ? $0.speed : nil)
        }
        Task { @MainActor in self.got += fixes.count; fixes.forEach(self.take) }
    }

    /// Losing the signal for a moment is normal. The phone keeps trying.
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { Task { @MainActor in self.errors += 1 } }
}

@MainActor @Observable
final class PlainProbe: NSObject, CLLocationManagerDelegate {
    var got = 0
    @ObservationIgnored let manager = CLLocationManager()
    func go() { manager.delegate = self; manager.startUpdatingLocation() }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) { Task { @MainActor in self.got += 1 } }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

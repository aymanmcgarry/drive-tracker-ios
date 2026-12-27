import CoreLocation
import Observation
import UIKit

/// Listens to the GPS while a drive is on, also with the phone locked, and hands over the finished drive.
@MainActor
@Observable
final class Recorder: NSObject {
    enum Problem: Equatable { case off, notPrecise }

    private var recording: Recording
    var tracker: DriveTracker? { recording.tracker }
    var problem: Problem?
    var isRecording: Bool { tracker != nil }

    @ObservationIgnored var onFinish: (DriveTracker, Date, SavedBy) -> Void = { _, _, _ in }
    @ObservationIgnored var distance: () -> Distance = { .miles }
    @ObservationIgnored var now: () -> Date = { Date() }
    /// How often it looks whether the car is parked, because a parked phone can stop sending readings.
    @ObservationIgnored var tick: TimeInterval = 30

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let live = LiveMiles()
    @ObservationIgnored private var wantsToStart = false
    @ObservationIgnored private var clock: Timer?

    /// The screen before the iPhone's own question about location.
    private(set) var isExplaining = false

    init(files: DriveFiles) {
        recording = Recording(files: files)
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
        if recording.isWaiting { return recover() }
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
            if manager.accuracyAuthorization == .fullAccuracy { return begin() }
            manager.requestTemporaryFullAccuracyAuthorization(withPurposeKey: "Draw") { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.wantsToStart else { return }
                    if self.manager.accuracyAuthorization == .fullAccuracy { self.begin() } else { self.stopAsking(.notPrecise) }
                }
            }
        }
    }

    private func stopAsking(_ problem: Problem) {
        wantsToStart = false
        self.problem = problem
    }

    private func begin() {
        recording.begin(at: now())
        listen()
    }

    private func listen() {
        guard let tracker else { return }
        wantsToStart = false
        problem = nil
        // Only allowed with the location background mode, which the app declares.
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        clock?.invalidate()
        clock = .scheduledTimer(withTimeInterval: tick, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkParked() }
        }
        live.begin(tracker, distance())
    }

    func end() { finish(recording.end(at: now())) }
    func checkParked() { finish(recording.endIfParked(at: now())) }

    func throwAway() {
        recording.throwAway()
        stop()
    }

    /// Location, or its precise setting, was switched off during a drive. Nothing more can be drawn, so what there is gets saved.
    func endIfForbidden(_ status: CLAuthorizationStatus, isPrecise: Bool = true) {
        let isOff = status == .denied || status == .restricted
        guard isRecording, isOff || !isPrecise else { return }
        problem = isOff ? .off : .notPrecise
        finish(recording.interrupt())
    }

    private func finish(_ over: Recording.Finished?) {
        guard let over else { return }
        stop()
        onFinish(over.tracker, over.end, over.by)
    }

    private func stop() {
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        clock?.invalidate()
        clock = nil
        live.end()
    }

    // MARK: Carrying on

    /// Says no when the phone is too full to write the drive down.
    @discardableResult
    func carryOn(_ old: DriveTracker) -> Bool {
        do { try recording.carryOn(old, now: now()) } catch { return false }
        listen()
        return true
    }

    /// After a crash or an empty battery.
    func recover() {
        live.clearLeftovers()
        switch recording.recover(at: now(), isAllowed: [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus)) {
        case .nothing: break
        case .goesOn: listen()
        case .over(let drive): finish(drive)
        }
    }

    func take(_ fix: Fix) {
        if recording.take(fix), let tracker { live.update(tracker, distance()) }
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
        Task { @MainActor in fixes.forEach(self.take) }
    }

    /// Losing the signal for a moment is normal. The phone keeps trying.
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

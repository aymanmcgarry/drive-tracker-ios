import CoreLocation
import Observation
import SwiftUI

/// Everything the screens show: the drives, the recording and the purchase.
@MainActor
@Observable
final class Model {
    enum SavedBy: Equatable {
        case you, parked, interrupted
    }

    struct Saved: Equatable {
        var id: UUID
        var by: SavedBy
    }

    let preferences: Preferences
    let purchases: Purchases
    let recorder: Recorder
    @ObservationIgnored let files: DriveFiles

    private(set) var drives: [Drive] = []
    /// The drive that was just finished, until the person closes it.
    private(set) var saved: Saved?
    private(set) var justPaid = false
    /// The price screen should open by itself as soon as the map is back.
    var priceIsDue = false
    var trouble: String?

    /// Kept while "Keep going" can still be tapped.
    @ObservationIgnored private var lastTracker: DriveTracker?
    @ObservationIgnored private var isNaming = false

    /// Until the first look at the receipt, the app goes by what it knew last time, so nothing turns gray for a blink.
    var list: DriveList { DriveList(drives, isPaid: purchases.hasLooked ? purchases.isPaid : preferences.hadPlan) }
    var planJustEnded: Bool { preferences.hadPlan && purchases.hasLooked && purchases.plan == .ended }

    init(files: DriveFiles, preferences: Preferences, purchases: Purchases? = nil, recorder: Recorder? = nil) {
        self.files = files
        self.preferences = preferences
        self.purchases = purchases ?? Purchases()
        self.recorder = recorder ?? Recorder(files: files)
        drives = files.load()
        self.recorder.distance = { [preferences] in preferences.distance }
        self.recorder.onFinish = { [weak self] tracker, end, by in self?.finish(tracker, end: end, by: by) }
        self.recorder.recover()
    }

    // MARK: Drives

    func drive(_ id: UUID) -> Drive? { drives.first { $0.id == id } }

    private func finish(_ tracker: DriveTracker, end: Date, by: SavedBy) {
        guard !tracker.isTooShort else { return files.dropCurrent() }
        let drive = Drive(tracker, end: end, color: drives.count % 3)
        guard keep(drive) else { return }
        files.dropCurrent()
        lastTracker = tracker
        saved = Saved(id: drive.id, by: by)
        Task { await nameDrives() }
    }

    /// "Keep going" after the app saved a drive on its own: the same drive carries on.
    func keepGoing() {
        guard let saved, let tracker = lastTracker else { return }
        // The saved drive goes only once the one that carries on is written down.
        guard recorder.carryOn(tracker) else { return trouble = say("There is no room left on this iPhone to save the drive. Make some room, then open Roadquilt again.") }
        delete(saved.id)
        self.saved = nil
        lastTracker = nil
    }

    var canKeepGoing: Bool { lastTracker != nil }

    /// The person looked at the finished drive and said it looks right.
    func approveSaved() {
        priceIsDue = saved.map { $0.by != .interrupted && isPriceMoment(after: $0.id) } ?? false
        closeSaved()
    }

    func closeSaved() {
        saved = nil
        lastTracker = nil
    }

    func rename(_ id: UUID, to name: String) {
        guard var drive = drive(id) else { return }
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        drive.name = String(clean.prefix(40))
        drive.needsName = false
        drive.hasOwnName = true
        keep(drive)
    }

    func delete(_ id: UUID) {
        do {
            let knewGray = list.gray.first?.id.uuidString == preferences.knownGray
            try files.delete(id)
            drives.removeAll { $0.id == id }
            // Someone who tidies up isn't told about the same gray drives again.
            if knewGray { preferences.knownGray = list.gray.first?.id.uuidString ?? "" }
        } catch { trouble = say("This drive couldn’t be deleted. Try again in a moment.") }
    }

    func deleteEverything() {
        do {
            try files.deleteEverything()
            closeSaved()
            preferences.lookedAround = false
        } catch { trouble = say("Some drives couldn’t be deleted. Try again in a moment.") }
        drives = files.load()
    }

    @discardableResult
    private func keep(_ drive: Drive) -> Bool {
        do { try files.save(drive) } catch {
            trouble = say("There is no room left on this iPhone to save the drive. Make some room, then open Roadquilt again.")
            return false
        }
        var list = list
        list.put(drive)
        drives = list.drives
        return true
    }

    /// Looks up the places a drive passed. Without internet the plain name stays and this tries again later.
    func nameDrives() async {
        guard !isNaming else { return }
        isNaming = true
        defer { isNaming = false }
        for drive in list.drives.filter(\.needsName).prefix(5) {
            guard let name = await PlaceNames.name(for: drive.path) else { return }
            guard var fresh = self.drive(drive.id), fresh.needsName else { continue }
            fresh.name = name
            fresh.needsName = false
            keep(fresh)
        }
    }

    // MARK: Paying

    /// Whether closing this drive is the one time the price screen opens by itself.
    func isPriceMoment(after id: UUID, now: Date = .now) -> Bool {
        guard let drive = drive(id) else { return false }
        return PriceMoment.isNow(
            alreadySeen: preferences.sawPrice, hasPlan: !purchases.hasLooked || purchases.plan != .none || preferences.hadPlan,
            hasPrice: !purchases.price.isEmpty, isRecording: recorder.isRecording, driveEnded: drive.end, now: now
        )
    }

    func didPay() { justPaid = true }
    func notePlan() { if purchases.isPaid { preferences.hadPlan = true } }
    func closePaidNote() { justPaid = false }

    // MARK: Starting up

    static func make() -> Model {
        #if DEBUG
        if let demo = Demo.model() { return demo }
        #endif
        let folder = URL.applicationSupportDirectory.appending(path: "Roadquilt")
        // Without its folder the app has nowhere to keep drives, and nothing else can work.
        let files = try! DriveFiles(folder: folder)
        // Drives have to be written while the phone is locked in a pocket.
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: folder.path)
        return Model(files: files, preferences: Preferences())
    }
}

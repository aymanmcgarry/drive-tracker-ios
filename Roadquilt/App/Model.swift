import CoreLocation
import Observation
import SwiftUI

/// Everything the screens show: the drives, the recording and the purchase.
@MainActor
@Observable
final class Model {
    struct Saved: Equatable {
        var id: UUID
        var by: SavedBy
    }

    let preferences: Preferences
    let purchases: Purchases
    let recorder: Recorder
    @ObservationIgnored let files: DriveFiles

    private var book: DriveBook
    var drives: [Drive] { book.drives }
    /// The drive that was just finished, until the person closes it.
    private(set) var saved: Saved?
    private(set) var justPaid = false
    /// The price screen should open by itself as soon as the map is back.
    var priceIsDue = false
    var trouble: String?

    /// Kept while "Keep going" can still be tapped.
    @ObservationIgnored private var lastTracker: DriveTracker?
    @ObservationIgnored private var isNaming = false
    /// Asks Apple. The tests answer themselves.
    @ObservationIgnored var lookUp: ([Spot]) async -> String? = { await PlaceNames.name(for: $0) }

    /// Nothing until the first look at the receipt.
    private var plan: PlanState? { purchases.hasLooked ? purchases.plan : nil }
    var list: DriveList { book.list(plan) }
    var planJustEnded: Bool { book.hasJustEnded(plan) }
    var card: MapCard? { book.card(plan, justPaid: justPaid) }

    init(files: DriveFiles, preferences: Preferences, purchases: Purchases? = nil, recorder: Recorder? = nil) {
        self.files = files
        self.preferences = preferences
        self.purchases = purchases ?? Purchases()
        self.recorder = recorder ?? Recorder(files: files)
        book = DriveBook(files: files, preferences: preferences)
        self.recorder.distance = { [preferences] in preferences.distance }
        self.recorder.onFinish = { [weak self] tracker, end, by in self?.finish(tracker, end: end, by: by) }
        self.recorder.recover()
    }

    // MARK: Drives

    func drive(_ id: UUID) -> Drive? { book.drive(id) }
    func door(to id: UUID) -> DriveBook.Door? { book.door(to: id, plan: plan) }
    /// Every drive as one file to send, gray or not.
    func export() -> URL? { book.export() }

    private func finish(_ tracker: DriveTracker, end: Date, by: SavedBy) {
        guard let drive = keep({ try book.finish(tracker, end: end) }) else { return }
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

    /// Closes a drive the person ended. Says whether it is a good moment for Apple's rating question, never together with the price.
    func doneLooking() -> Bool {
        guard book.isRatingMoment else {
            approveSaved()
            return false
        }
        closeSaved()
        return true
    }

    func closeSaved() {
        saved = nil
        lastTracker = nil
    }

    func rename(_ id: UUID, to name: String) { _ = keep { try book.rename(id, to: name) } }

    func delete(_ id: UUID) {
        do { try book.delete(id, plan: plan) } catch { trouble = say("This drive couldn’t be deleted. Try again in a moment.") }
    }

    func deleteEverything() {
        do {
            try book.deleteEverything()
            closeSaved()
        } catch { trouble = say("Some drives couldn’t be deleted. Try again in a moment.") }
    }

    private func keep<Result>(_ save: () throws -> Result?) -> Result? {
        do { return try save() } catch {
            trouble = say("There is no room left on this iPhone to save the drive. Make some room, then open Roadquilt again.")
            return nil
        }
    }

    /// Looks up the places a drive passed. Without internet the plain name stays and this tries again later.
    func nameDrives() async {
        guard !isNaming else { return }
        isNaming = true
        defer { isNaming = false }
        for drive in book.waitingForNames {
            guard let name = await lookUp(drive.path) else { return }
            _ = keep { try book.suggest(name, for: drive.id) }
        }
    }

    // MARK: Paying

    /// Whether closing this drive is the one time the price screen opens by itself.
    func isPriceMoment(after id: UUID, now: Date = .now) -> Bool {
        book.isPriceMoment(after: id, plan: plan, hasPrice: !purchases.price.isEmpty, isRecording: recorder.isRecording, now: now)
    }

    func didPay() { justPaid = true }
    func notePlan() { book.note(plan) }
    func close(_ card: MapCard) {
        justPaid = false
        book.close(card, plan: plan)
    }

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

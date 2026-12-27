import Foundation

/// Every drive on the phone and what may be done with them. The app's own classes only pass taps on to this,
/// so what is saved, opened and said can be tested without an iPhone.
///
/// `plan` is nil until the app has looked at the receipt. Until then it goes by what it knew last time, so nothing turns gray for a blink.
struct DriveBook {
    let files: DriveFiles
    let preferences: Preferences
    private(set) var drives: [Drive]

    init(files: DriveFiles, preferences: Preferences) {
        (self.files, self.preferences) = (files, preferences)
        drives = files.load()
    }

    func drive(_ id: UUID) -> Drive? { drives.first { $0.id == id } }

    // MARK: Saving

    /// Keeps a finished drive, or nothing when it hardly moved. When the phone is full it throws, and what was recorded stays.
    mutating func finish(_ tracker: DriveTracker, end: Date) throws -> Drive? {
        guard !tracker.isTooShort else {
            files.dropCurrent()
            return nil
        }
        let drive = Drive(tracker, end: end, color: drives.count % 3)
        try keep(drive)
        files.dropCurrent()
        return drive
    }

    /// The person typed a name.
    mutating func rename(_ id: UUID, to name: String) throws {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var drive = drive(id), !clean.isEmpty else { return }
        drive.name = String(clean.prefix(40))
        drive.needsName = false
        drive.hasOwnName = true
        try keep(drive)
    }

    /// The places along the way were found. A name typed in the meantime stays.
    mutating func suggest(_ name: String, for id: UUID) throws {
        guard var drive = drive(id), drive.needsName else { return }
        drive.name = name
        drive.needsName = false
        try keep(drive)
    }

    /// A few at a time, newest first.
    var waitingForNames: [Drive] { Array(DriveList(drives, isPaid: true).drives.filter(\.needsName).prefix(5)) }

    mutating func delete(_ id: UUID, plan: PlanState?) throws {
        let knewGray = list(plan).gray.first?.id.uuidString == preferences.knownGray
        try files.delete(id)
        drives.removeAll { $0.id == id }
        // Someone who tidies up isn't told about the same gray drives again.
        if knewGray { preferences.knownGray = list(plan).gray.first?.id.uuidString ?? "" }
    }

    /// Also when it stops halfway, what is left on the phone is what shows.
    mutating func deleteEverything() throws {
        defer { drives = files.load() }
        try files.deleteEverything()
        preferences.lookedAround = false
    }

    private mutating func keep(_ drive: Drive) throws {
        try files.save(drive)
        drives.removeAll { $0.id == drive.id }
        drives.append(drive)
    }

    /// All drives in one file, also the gray ones. They belong to the person, plan or not.
    func export(to folder: URL = FileManager.default.temporaryDirectory) -> URL? {
        guard !drives.isEmpty else { return nil }
        let file = folder.appendingPathComponent("Roadquilt drives.gpx")
        guard (try? GPX.file(list(nil).drives).write(to: file, atomically: true, encoding: .utf8)) != nil else { return nil }
        return file
    }

    // MARK: The plan

    func list(_ plan: PlanState?) -> DriveList { DriveList(drives, isPaid: plan?.isPaid ?? preferences.hadPlan) }

    func hasJustEnded(_ plan: PlanState?) -> Bool { preferences.hadPlan && plan == .ended }

    /// Remembers a running plan, to say it once when it ends.
    func note(_ plan: PlanState?) { if plan?.isPaid == true { preferences.hadPlan = true } }

    func card(_ plan: PlanState?, justPaid: Bool) -> MapCard? {
        MapCard.pick(list(plan), plan: plan ?? .none, justPaid: justPaid, planJustEnded: hasJustEnded(plan),
                     knownGray: preferences.knownGray, closedLockScreenTip: preferences.closedLockScreenTip)
    }

    /// The person tapped the card, so it doesn't come back.
    func close(_ card: MapCard, plan: PlanState?) {
        switch card {
        case .planRuns, .paymentFailed: break
        case .planEnded: preferences.hadPlan = false
        case .gray: preferences.knownGray = list(plan).gray.first?.id.uuidString ?? ""
        case .lockScreen: preferences.closedLockScreenTip = true
        }
    }

    enum Door: Equatable {
        case open, price
        /// Someone whose payment failed has a plan already. Buying a second time wouldn't help.
        case managePlan
    }

    /// What a tap on a drive leads to. Nothing when the drive is gone.
    func door(to id: UUID, plan: PlanState?) -> Door? {
        guard let drive = drive(id) else { return nil }
        guard list(plan).isGray(drive) else { return .open }
        return plan == .paymentFailed(stillOpen: false) ? .managePlan : .price
    }

    /// Whether closing this drive is the one time the price screen opens by itself.
    func isPriceMoment(after id: UUID, plan: PlanState?, hasPrice: Bool, isRecording: Bool, now: Date) -> Bool {
        guard let drive = drive(id) else { return false }
        return PriceMoment.isNow(alreadySeen: preferences.sawPrice, hasPlan: plan != PlanState.none || preferences.hadPlan,
                                 hasPrice: hasPrice, isRecording: isRecording, driveEnded: drive.end, now: now)
    }

    /// Apple's rating question, after a drive that went well and never early on.
    var isRatingMoment: Bool { [5, 25, 100].contains(drives.count) }
}

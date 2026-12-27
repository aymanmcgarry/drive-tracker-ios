import Foundation

/// The drive that is being recorded: when it is written down, when it ends and with which time.
/// Recorder brings the GPS and the clock and does nothing by itself, so all of this can be tested without an iPhone.
struct Recording {
    /// A drive that is over, and why.
    struct Finished: Equatable {
        var tracker: DriveTracker
        var end: Date
        var by: SavedBy
    }

    /// What was found on the phone when the app opened.
    enum Found: Equatable {
        case nothing
        /// It was going just now, so it carries on.
        case goesOn
        case over(Finished)
    }

    let files: DriveFiles
    private(set) var tracker: DriveTracker?

    init(files: DriveFiles) { self.files = files }

    /// A drive that couldn't be saved, because the phone was full, still waits.
    var isWaiting: Bool { tracker == nil && files.readCurrent() != nil }

    /// Written down before the first meter, so a dead battery can't take it. A full phone still records, and every new point tries again.
    mutating func begin(at now: Date) {
        let new = DriveTracker(started: now)
        try? files.beginCurrent(new)
        tracker = new
    }

    /// "Keep going" after the drive was saved: the same drive, with twenty fresh minutes. Throws when the phone is too full to write it down.
    mutating func carryOn(_ old: DriveTracker, now: Date) throws {
        let again = DriveTracker(started: old.started, points: old.points, now: now)
        try files.beginCurrent(again)
        tracker = again
    }

    /// Says whether the reading moved the drive along.
    mutating func take(_ fix: Fix) -> Bool {
        guard var moved = tracker, let point = moved.take(fix) else { return false }
        tracker = moved
        do { try files.addToCurrent(point) } catch { try? files.beginCurrent(moved) }
        return true
    }

    /// The person ended it. A while after parking, the time spent sitting still isn't counted.
    mutating func end(at now: Date) -> Finished? {
        guard let tracker else { return nil }
        let sat = now.timeIntervalSince(tracker.lastTime)
        return finish(tracker, sat < DriveTracker.parkingTime ? now : tracker.lastTime, .you)
    }

    /// Ends the drive when the car hasn't moved for twenty minutes.
    mutating func endIfParked(at now: Date) -> Finished? {
        guard let tracker, tracker.hasParked(at: now) else { return nil }
        let ended = tracker.endedWhereParked()
        return finish(ended, ended.lastTime, .parked)
    }

    /// Location was switched off, so nothing more can be drawn. What there is gets saved.
    mutating func interrupt() -> Finished? {
        guard let tracker else { return nil }
        return finish(tracker, tracker.lastTime, .interrupted)
    }

    mutating func throwAway() {
        tracker = nil
        files.dropCurrent()
    }

    /// After a crash or an empty battery: carry on if it was just now and location is allowed, otherwise save what there is.
    mutating func recover(at now: Date, isAllowed: Bool) -> Found {
        guard let old = files.readCurrent() else { return .nothing }
        let left = DriveTracker(started: old.started, points: old.points)
        if isAllowed, !left.hasParked(at: now) {
            tracker = left
            return .goesOn
        }
        let ended = left.endedWhereParked()
        return .over(Finished(tracker: ended, end: ended.lastTime, by: .interrupted))
    }

    /// What was written down stays until the drive is saved.
    private mutating func finish(_ over: DriveTracker, _ end: Date, _ by: SavedBy) -> Finished {
        tracker = nil
        return Finished(tracker: over, end: end, by: by)
    }
}

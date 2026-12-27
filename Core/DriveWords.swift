import Foundation

/// How a drive came to its end.
enum SavedBy: Equatable {
    case you, parked, interrupted
}

/// What the screens say about one drive.
extension Drive {
    static func count(_ count: Int) -> String { count == 1 ? say("1 drive") : say("\(count) drives") }

    func rows(_ distance: Distance, withSpeed: Bool = true) -> [(String, String)] {
        let rows = [(distance == .miles ? say("Miles") : say("Kilometers"), distance.number(meters)), (say("Hours"), Clock.hours(seconds))]
        return withSpeed ? rows + [(say("Average \(distance.speedWord)"), distance.speed(metersPerSecond))] : rows
    }

    /// "10.7 miles, 38 minutes", under the name on the picture people send.
    func summary(_ distance: Distance) -> String { "\(distance.number(meters)) \(distance.word), \(Clock.words(seconds))" }

    /// Why the app ended a drive by itself, with the time it ended.
    func savedNote(_ by: SavedBy, locale: Locale = .autoupdatingCurrent, zone: TimeZone = .current) -> String {
        let time = end.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: zone))
        return by == .parked ? say("You parked at \(time), so it ends there.") : say("Recording stopped at \(time).")
    }

    /// The road that may leave the phone. Nothing when the drive is too short to hide both ends.
    func sharedPath(hidesEnds: Bool) -> [Spot]? { hidesEnds ? Path.hidingEnds(path, by: Path.nearHome) : path }
}

extension DriveTracker {
    /// How long the drive has been going, in words.
    func timeWords(at now: Date) -> String { Clock.words(max(0, now.timeIntervalSince(started))) }

    /// "7.1 miles, 12 minutes", before ending it.
    func summary(_ distance: Distance, at now: Date) -> String { "\(distance.number(meters)) \(distance.word), \(timeWords(at: now))" }
}

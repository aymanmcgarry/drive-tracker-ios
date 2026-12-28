import Foundation

/// What a poster shows: one month, with the roads already cut near home when the person wants that.
struct PosterContent {
    var month: RoadMonth
    var distance: Distance
    /// Drives that can be drawn. A short one is left out when its ends are hidden, but it still counts.
    var roads: [(drive: Drive, path: [Spot])]

    init(_ month: RoadMonth, distance: Distance, hidesEnds: Bool) {
        self.month = month
        self.distance = distance
        roads = month.drives.compactMap { drive in
            drive.sharedPath(hidesEnds: hidesEnds).map { (drive, $0) }
        }
    }

    var total: String { "\(distance.number(month.meters)) \(distance.word)" }
    var count: String { Drive.count(month.drives.count) }
    /// For VoiceOver, which can't read the picture.
    var summary: String { "\(count), \(total)" }
    var name: String { month.month.name }
    var year: String { month.month.year.plain() }
}

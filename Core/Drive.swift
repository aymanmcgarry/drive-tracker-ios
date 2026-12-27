import Foundation

/// A finished drive, as it is kept on the phone.
struct Drive: Codable, Identifiable, Equatable, Hashable {
    /// Goes up when the way drives are kept changes. Every update has to open the files of all earlier formats.
    static let format = 1
    /// The format this drive was written in. Missing in drives from test builds before there were formats.
    var format: Int? = Drive.format
    var id = UUID()
    var name: String
    /// True until the places along the way have been looked up, which needs internet.
    var needsName: Bool
    /// True once the person typed a name. Missing in drives saved before this was kept.
    var hasOwnName: Bool?
    var start: Date
    var end: Date
    var meters: Double
    var line: String
    /// Which sign color the drive has in the list.
    var color: Int

    var path: [Spot] { Path.decode(line) }
    var seconds: TimeInterval { max(0, end.timeIntervalSince(start)) }
    var metersPerSecond: Double { seconds > 0 ? meters / seconds : 0 }

    /// "Saturday, December 19", and with the year once that year is over. In the calendar of the posters, also on an iPhone set to the Islamic one.
    var day: String { day() }
    func day(now: Date = .now, locale: Locale = .autoupdatingCurrent, calendar: Calendar = Month.calendar()) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).weekday(.wide).month(.wide).day()
        if !calendar.isDate(start, equalTo: now, toGranularity: .year) { style = style.year() }
        return start.formatted(style)
    }

    init(name: String, needsName: Bool = false, start: Date, end: Date, meters: Double, path: [Spot], color: Int) {
        self.name = name
        self.needsName = needsName
        self.start = start
        self.end = end
        self.meters = meters
        self.line = Path.encode(Path.simplify(path, tolerance: 3))
        self.color = color
    }

    init(_ tracker: DriveTracker, end: Date, color: Int, calendar: Calendar = .current) {
        self.init(name: DriveName.plain(tracker.started, calendar: calendar), needsName: true, start: tracker.started,
                  end: max(end, tracker.lastTime), meters: tracker.meters, path: tracker.points.map(\.spot), color: color)
    }
}

/// What free opens: the latest ten drives. Older ones stay saved and turn gray.
struct DriveList: Equatable {
    static let freeDrives = 10

    /// Newest first.
    let drives: [Drive]
    let isPaid: Bool
    private let grayIDs: Set<UUID>

    init(_ drives: [Drive], isPaid: Bool) {
        let sorted = drives.sorted { $0.start > $1.start }
        self.drives = sorted
        self.isPaid = isPaid
        grayIDs = isPaid ? [] : Set(sorted.dropFirst(Self.freeDrives).map(\.id))
    }

    var open: [Drive] { isPaid ? drives : Array(drives.prefix(Self.freeDrives)) }
    var gray: [Drive] { isPaid ? [] : Array(drives.dropFirst(Self.freeDrives)) }
    var meters: Double { drives.reduce(0) { $0 + $1.meters } }

    func isGray(_ drive: Drive) -> Bool { grayIDs.contains(drive.id) }
}

enum DriveName {
    /// Used until there is internet to look up places, like "Saturday morning drive".
    static func plain(_ date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.weekdaySymbols[calendar.component(.weekday, from: date) - 1]
        return switch calendar.component(.hour, from: date) {
        case 4..<12: say("\(day) morning drive")
        case 12..<17: say("\(day) afternoon drive")
        case 17..<21: say("\(day) evening drive")
        default: say("\(day) night drive")
        }
    }

    /// The three spots worth looking up: start, the farthest point from it, and the end.
    static func spots(_ path: [Spot]) -> (start: Spot, far: Spot, end: Spot)? {
        guard let start = path.first, let end = path.last,
              let far = path.max(by: { start.meters(to: $0) < start.meters(to: $1) }) else { return nil }
        return (start, far, end)
    }

    static func from(start: String?, far: String?, end: String?, isLoop: Bool) -> String? {
        if isLoop { return (far ?? end).map { say("\($0) loop") } }
        guard let end else { return nil }
        guard let start, start != end else { return say("Around \(end)") }
        return say("\(start) to \(end)")
    }

    static func isLoop(_ path: [Spot]) -> Bool {
        guard let ends = spots(path) else { return false }
        let gap = ends.start.meters(to: ends.end)
        return gap < 1600 && ends.start.meters(to: ends.far) > gap * 2
    }
}

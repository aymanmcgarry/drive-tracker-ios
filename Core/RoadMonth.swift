import Foundation

/// A month of a year, always counted the same way, whatever calendar the iPhone shows.
struct Month: Hashable, Comparable, Identifiable {
    var year: Int
    var month: Int

    var id: Int { year * 12 + month }
    static func < (a: Month, b: Month) -> Bool { a.id < b.id }

    static func calendar(_ zone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    init(year: Int, month: Int) { (self.year, self.month) = (year, month) }

    init(_ date: Date, zone: TimeZone = .current) {
        let parts = Month.calendar(zone).dateComponents([.year, .month], from: date)
        self.init(year: parts.year!, month: parts.month!)
    }

    var first: Date { Month.calendar().date(from: DateComponents(year: year, month: month, day: 1, hour: 12))! }
    var days: Int { Month.calendar().range(of: .day, in: .month, for: first)!.count }
    /// With a capital letter in every language, because it stands alone on a poster.
    var name: String { name(in: .autoupdatingCurrent) }
    func name(in locale: Locale) -> String {
        // The same calendar as everywhere here, or an iPhone set to the Islamic calendar would name another month.
        var style = Date.FormatStyle.dateTime.month(.wide).locale(locale)
        style.calendar = Month.calendar()
        let name = first.formatted(style)
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// "November", and "November 2026" once that year is over.
    func tab(now: Date = .now) -> String { year == Month(now).year ? name : "\(name) \(year.plain())" }

    /// How many empty places come before the 1st in a calendar.
    func lead(firstWeekday: Int = Calendar.current.firstWeekday) -> Int {
        (Month.calendar().component(.weekday, from: first) - firstWeekday + 7) % 7
    }
}

/// Everything driven in one month.
struct RoadMonth: Identifiable, Equatable {
    var month: Month
    /// Oldest first.
    var drives: [Drive]

    var id: Int { month.id }
    var meters: Double { drives.reduce(0) { $0 + $1.meters } }
    var seconds: Double { drives.reduce(0) { $0 + $1.seconds } }

    /// Newest month first. Months without a drive are left out.
    static func all(_ drives: [Drive], zone: TimeZone = .current) -> [RoadMonth] {
        Dictionary(grouping: drives) { Month($0.start, zone: zone) }
            .map { RoadMonth(month: $0, drives: $1.sorted { $0.start < $1.start }) }
            .sorted { $0.month > $1.month }
    }
}

/// Fits roads into a rectangle as plain lines. There is no map behind them.
enum RoadDrawing {
    struct Point: Equatable {
        var x: Double
        var y: Double
    }

    private struct Box {
        var left = Double.infinity, right = -Double.infinity, top = Double.infinity, bottom = -Double.infinity
        var width: Double { max(right - left, 0) }
        var height: Double { max(bottom - top, 0) }

        mutating func add(_ point: Point) {
            (left, right) = (min(left, point.x), max(right, point.x))
            (top, bottom) = (min(top, point.y), max(bottom, point.y))
        }

        mutating func add(_ box: Box) {
            (left, right) = (min(left, box.left), max(right, box.right))
            (top, bottom) = (min(top, box.top), max(bottom, box.bottom))
        }

        func gap(to other: Box) -> Double {
            hypot(max(0, max(left, other.left) - min(right, other.right)), max(0, max(top, other.top) - min(bottom, other.bottom)))
        }
    }

    /// Flat meters around a latitude, with north up.
    private static func flatten(_ path: [Spot], around latitude: Double) -> [Point] {
        let degree = 111_320.0, squeeze = max(0.05, cos(latitude * .pi / 180))
        return path.map { Point(x: $0.longitude * degree * squeeze, y: -$0.latitude * degree) }
    }

    private static func box(_ points: [Point]) -> Box {
        var box = Box()
        points.forEach { box.add($0) }
        return box
    }

    /// Roads far away from the rest, like on a trip by plane, get their own corner. Otherwise everything would shrink to dots.
    static func fit(_ paths: [[Spot]], width: Double, height: Double, apart: Double = 250_000) -> [[Point]] {
        let paths = paths.filter { $0.count > 1 }
        guard !paths.isEmpty else { return [] }
        var groups: [(box: Box, paths: [[Spot]])] = []
        for path in paths {
            var joined = (box: box(flatten(path, around: path[0].latitude)), paths: [path]), others: [(box: Box, paths: [[Spot]])] = []
            for group in groups {
                if group.box.gap(to: joined.box) < apart {
                    joined.box.add(group.box)
                    joined.paths = group.paths + joined.paths
                } else { others.append(group) }
            }
            groups = others + [joined]
        }
        groups.sort { $0.paths.reduce(0) { $0 + Path.length($1) } > $1.paths.reduce(0) { $0 + Path.length($1) } }
        guard groups.count > 1 else { return place(groups[0].paths, x: 0, y: 0, width: width, height: height) }
        let corners = groups.dropFirst().prefix(4), gap = min(width, height) * 0.06, tall = height * 0.7
        var lines = place(groups[0].paths, x: 0, y: 0, width: width, height: tall - gap)
        let wide = (width - gap * Double(corners.count - 1)) / Double(corners.count)
        for (index, group) in corners.enumerated() {
            lines += place(group.paths, x: Double(index) * (wide + gap), y: tall, width: wide, height: height - tall)
        }
        return lines
    }

    private static func place(_ paths: [[Spot]], x: Double, y: Double, width: Double, height: Double) -> [[Point]] {
        let flat = paths.map { flatten($0, around: paths[0][0].latitude) }
        var all = Box()
        flat.forEach { all.add(box($0)) }
        let scale = min(width / max(all.width, 1), height / max(all.height, 1))
        let middle = Point(x: (all.left + all.right) / 2, y: (all.top + all.bottom) / 2)
        return flat.map { line in
            var out: [Point] = []
            for (index, point) in line.enumerated() {
                let spot = Point(x: x + width / 2 + (point.x - middle.x) * scale, y: y + height / 2 + (point.y - middle.y) * scale)
                // Bends smaller than a hair can't be seen, but would slow the drawing down.
                if let last = out.last, index < line.count - 1, hypot(spot.x - last.x, spot.y - last.y) < 0.6 { continue }
                out.append(spot)
            }
            return out
        }
    }
}

import Foundation

enum Distance: String, CaseIterable {
    case miles, kilometers

    var meters: Double { self == .miles ? 1609.344 : 1000 }
    var word: String { self == .miles ? "miles" : "km" }
    var short: String { self == .miles ? "mi" : "km" }
    var speedWord: String { self == .miles ? "mph" : "km/h" }

    /// 19.8, or 286 from a hundred up.
    func number(_ length: Double) -> String {
        let value = length / meters
        return value >= 99.95 ? Self.whole(value) : String(format: "%.1f", value)
    }

    func speed(_ metersPerSecond: Double) -> String { Self.whole(metersPerSecond * 3600 / meters) }

    private static func whole(_ value: Double) -> String {
        var digits = Array(String(Int(value.rounded())))
        var index = digits.count - 3
        while index > 0 {
            digits.insert(",", at: index)
            index -= 3
        }
        return String(digits)
    }
}

enum Clock {
    /// 2:14
    static func hours(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    /// 2 hours 14 minutes
    static func words(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded()), h = minutes / 60, m = minutes % 60
        let hours = h == 1 ? "1 hour" : "\(h) hours", rest = m == 1 ? "1 minute" : "\(m) minutes"
        if h == 0 { return rest }
        return m == 0 ? hours : "\(hours) \(rest)"
    }
}

enum GPX {
    /// One file with every drive in it. Other map apps can open it.
    static func file(_ drives: [Drive]) -> String {
        let dates = ISO8601DateFormatter()
        func safe(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        }
        var out = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<gpx version=\"1.1\" creator=\"Roadprint\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n"
        for drive in drives {
            out += "<trk><name>\(safe(drive.name))</name><desc>\(dates.string(from: drive.start)) to \(dates.string(from: drive.end))</desc><trkseg>\n"
            for spot in drive.path { out += String(format: "<trkpt lat=\"%.5f\" lon=\"%.5f\"/>\n", spot.latitude, spot.longitude) }
            out += "</trkseg></trk>\n"
        }
        return out + "</gpx>\n"
    }
}

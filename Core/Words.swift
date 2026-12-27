import Foundation

enum Distance: String, CaseIterable {
    case miles, kilometers

    /// Before the person picks one: what their country uses. The UK drives in miles.
    static func usual(_ locale: Locale = .current) -> Distance { locale.measurementSystem == .metric ? .kilometers : .miles }

    var meters: Double { self == .miles ? 1609.344 : 1000 }
    var word: String { self == .miles ? say("miles") : say("km") }
    var short: String { self == .miles ? say("mi") : say("km") }
    var speedWord: String { self == .miles ? say("mph") : say("km/h") }

    /// What hiding your home does to one drive, in the units the person picked. See Path.nearHome.
    var homeCut: String { self == .miles ? say("Cuts the first and last half mile") : say("Cuts the first and last 800 m") }
    var homeCutEveryDrive: String { self == .miles ? say("Cuts the first and last half mile of every drive") : say("Cuts the first and last 800 m of every drive") }

    /// 19.8, or 286 from a hundred up.
    func number(_ length: Double, locale: Locale = .current) -> String {
        let value = length / meters
        return value.formatted(.number.precision(.fractionLength(value >= 99.95 ? 0 : 1)).locale(locale))
    }

    /// Whole miles, and never 0, like on a highway sign.
    func onSign(_ length: Double, locale: Locale = .current) -> String {
        max(1, (length / meters).rounded()).formatted(.number.precision(.fractionLength(0)).locale(locale))
    }

    func speed(_ metersPerSecond: Double, locale: Locale = .current) -> String {
        (metersPerSecond * 3600 / meters).formatted(.number.precision(.fractionLength(0)).locale(locale))
    }
}

extension Int {
    /// In the digits the person's iPhone uses, without a comma. For years, days and counts.
    func plain(_ locale: Locale = .current) -> String { formatted(.number.grouping(.never).locale(locale)) }
}

enum Clock {
    /// 2:14
    static func hours(_ seconds: TimeInterval, locale: Locale = .current) -> String {
        let minutes = Int((seconds / 60).rounded())
        return "\((minutes / 60).plain(locale)):\((minutes % 60).formatted(.number.precision(.integerLength(2)).locale(locale)))"
    }

    /// 2 hours 14 minutes
    static func words(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded()), h = minutes / 60, m = minutes % 60
        let hours = h == 1 ? say("1 hour") : say("\(h) hours"), rest = m == 1 ? say("1 minute") : say("\(m) minutes")
        if h == 0 { return rest }
        return m == 0 ? hours : together(hours, rest)
    }
}

enum GPX {
    /// One file with every drive in it. Other map apps can open it.
    static func file(_ drives: [Drive]) -> String {
        let dates = ISO8601DateFormatter()
        func safe(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        }
        var out = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<gpx version=\"1.1\" creator=\"Roadquilt\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n"
        for drive in drives {
            out += "<trk><name>\(safe(drive.name))</name><desc>\(dates.string(from: drive.start)) to \(dates.string(from: drive.end))</desc><trkseg>\n"
            for spot in drive.path { out += String(format: "<trkpt lat=\"%.5f\" lon=\"%.5f\"/>\n", spot.latitude, spot.longitude) }
            out += "</trkseg></trk>\n"
        }
        return out + "</gpx>\n"
    }
}

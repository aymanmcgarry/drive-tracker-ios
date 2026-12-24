import Foundation

struct Spot: Codable, Equatable, Hashable {
    var latitude: Double
    var longitude: Double

    func meters(to other: Spot) -> Double {
        let radius = 6_371_008.8, rad = Double.pi / 180
        let dLat = (other.latitude - latitude) * rad, dLon = (other.longitude - longitude) * rad
        let a = pow(sin(dLat / 2), 2) + cos(latitude * rad) * cos(other.latitude * rad) * pow(sin(dLon / 2), 2)
        return 2 * radius * asin(min(1, sqrt(a)))
    }

    /// The point a share of the way to another one. Good enough over the short gaps inside a drive.
    func toward(_ other: Spot, _ share: Double) -> Spot {
        Spot(latitude: latitude + (other.latitude - latitude) * share,
             longitude: longitude + (other.longitude - longitude) * share)
    }
}

enum Path {
    /// How much is cut off each end when home is hidden: half a mile.
    static let nearHome = 804.7

    static func length(_ path: [Spot]) -> Double {
        zip(path, path.dropFirst()).reduce(0) { $0 + $1.0.meters(to: $1.1) }
    }

    /// Drops points that sit on a nearly straight line, so a long drive takes little room.
    static func simplify(_ path: [Spot], tolerance: Double) -> [Spot] {
        guard path.count > 2 else { return path }
        let origin = path[0], metersPerDegree = 111_320.0, squeeze = cos(origin.latitude * .pi / 180)
        let flat = path.map { (x: ($0.longitude - origin.longitude) * metersPerDegree * squeeze,
                               y: ($0.latitude - origin.latitude) * metersPerDegree) }
        var keep = [Bool](repeating: false, count: path.count)
        keep[0] = true
        keep[path.count - 1] = true
        var work = [(0, path.count - 1)]
        while let (first, last) = work.popLast() {
            guard last - first > 1 else { continue }
            let a = flat[first], b = flat[last]
            let dx = b.x - a.x, dy = b.y - a.y, span = dx * dx + dy * dy
            var far = 0.0, farthest = first
            for index in (first + 1)..<last {
                let p = flat[index]
                let along = span == 0 ? 0 : max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / span))
                let away = hypot(p.x - a.x - along * dx, p.y - a.y - along * dy)
                if away > far { (far, farthest) = (away, index) }
            }
            if far > tolerance {
                keep[farthest] = true
                work.append((first, farthest))
                work.append((farthest, last))
            }
        }
        return zip(path, keep).compactMap { $1 ? $0 : nil }
    }

    /// Cuts a distance off both ends, and more when the road was still circling close by.
    /// Returns nil when the path is too short to hide its ends.
    static func hidingEnds(_ path: [Spot], by meters: Double) -> [Spot]? {
        guard length(path) > meters * 2.5 else { return nil }
        func cut(_ path: [Spot]) -> [Spot] {
            guard let home = path.first else { return [] }
            var left = meters
            for index in 1..<path.count {
                let step = path[index - 1].meters(to: path[index])
                if step > left {
                    let edge = path[index - 1].toward(path[index], max(0, left) / step)
                    if home.meters(to: edge) >= meters / 2 { return [edge] + path[index...] }
                }
                left -= step
            }
            return []
        }
        let shared = cut(cut(path).reversed())
        return shared.count > 1 ? shared.reversed() : nil
    }

    // The common "encoded polyline" text format: about one meter exact, and small.

    static func encode(_ path: [Spot]) -> String {
        var out: [UInt8] = [], lastLat = 0, lastLon = 0
        func put(_ value: Int) {
            var v = value < 0 ? ~(value << 1) : value << 1
            while v >= 0x20 {
                out.append(UInt8((0x20 | (v & 0x1f)) + 63))
                v >>= 5
            }
            out.append(UInt8(v + 63))
        }
        for spot in path {
            let lat = Int((spot.latitude * 1e5).rounded()), lon = Int((spot.longitude * 1e5).rounded())
            put(lat - lastLat)
            put(lon - lastLon)
            (lastLat, lastLon) = (lat, lon)
        }
        return String(decoding: out, as: UTF8.self)
    }

    static func decode(_ text: String) -> [Spot] {
        var path: [Spot] = [], lat = 0, lon = 0
        var bytes = text.utf8.makeIterator()
        func next() -> Int? {
            var result = 0, shift = 0
            while let byte = bytes.next() {
                let v = Int(byte) - 63
                guard v >= 0, shift < 60 else { return nil }
                result |= (v & 0x1f) << shift
                shift += 5
                if v < 0x20 { return result & 1 == 1 ? ~(result >> 1) : result >> 1 }
            }
            return nil
        }
        while let a = next(), let b = next() {
            lat += a
            lon += b
            path.append(Spot(latitude: Double(lat) / 1e5, longitude: Double(lon) / 1e5))
        }
        return path
    }
}

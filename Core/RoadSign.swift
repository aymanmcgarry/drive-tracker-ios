import Foundation

/// The person's own distance sign: the places they drove to, and how far along the road each one is.
struct SignPlace: Identifiable, Equatable {
    /// The drive that reached it.
    var id: UUID
    /// The farthest point of that drive.
    var spot: Spot
    /// Along the road, from where the drive started to that point.
    var meters: Double
    /// What the person called the drive. Then the sign says that, and no town has to be looked up.
    var ownName: String?
    /// The drive's name, for when there is no internet to look up the town.
    var driveName: String

    struct Row: Identifiable, Equatable {
        var id: UUID
        var name: String
        var meters: Double
    }

    /// More places than fit on the sign, because two of them can turn out to be the same town.
    static let looked = 8
    static let shown = 4

    /// The farthest first. Drives that ended up around the same spot count once, with the longest way there.
    static func farthest(_ drives: [Drive], sameSpot: Double = 4000) -> [SignPlace] {
        var places: [SignPlace] = []
        for place in drives.compactMap(SignPlace.init).sorted(by: { $0.meters > $1.meters }) {
            guard places.count < looked else { break }
            if places.contains(where: { $0.spot.meters(to: place.spot) < sameSpot }) { continue }
            places.append(place)
        }
        return places
    }

    /// The nearest on top and the farthest at the bottom, the way highway signs do it.
    static func rows(_ places: [SignPlace], towns: [UUID: String]) -> [Row] {
        var rows: [Row] = []
        for place in places where rows.count < shown {
            let name = place.ownName ?? towns[place.id] ?? place.driveName
            if rows.contains(where: { $0.name.lowercased() == name.lowercased() }) { continue }
            rows.append(Row(id: place.id, name: name, meters: place.meters))
        }
        return rows.reversed()
    }
}

extension SignPlace {
    init?(_ drive: Drive) {
        let path = drive.path
        guard let start = path.first, let far = path.indices.max(by: { start.meters(to: path[$0]) < start.meters(to: path[$1]) }), far > 0 else { return nil }
        self.init(id: drive.id, spot: path[far], meters: Path.length(Array(path[...far])), ownName: drive.hasOwnName == true ? drive.name : nil, driveName: drive.name)
    }
}

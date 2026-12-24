import CoreLocation

/// Asks Apple which towns a drive started in, reached and ended in.
enum PlaceNames {
    static func name(for path: [Spot]) async -> String? {
        guard let spots = DriveName.spots(path) else { return nil }
        let coder = CLGeocoder()
        do {
            let start = try await town(spots.start, coder), far = try await town(spots.far, coder), end = try await town(spots.end, coder)
            return DriveName.from(start: start, far: far, end: end, isLoop: DriveName.isLoop(path))
        } catch { return nil }
    }

    /// The towns for the person's own road sign. Without internet it stops, and the sign shows the names of the drives.
    @MainActor
    static func towns(for places: [SignPlace], found: (UUID, String) -> Void) async {
        let coder = CLGeocoder()
        for place in places where place.ownName == nil {
            guard !Task.isCancelled else { return }
            do { if let town = try await town(place.spot, coder) { found(place.id, town) } } catch { return }
        }
    }

    private static func town(_ spot: Spot, _ coder: CLGeocoder) async throws -> String? {
        let place = try await coder.reverseGeocodeLocation(CLLocation(latitude: spot.latitude, longitude: spot.longitude)).first
        return place?.locality ?? place?.subAdministrativeArea ?? place?.administrativeArea
    }
}

import Foundation

/// One reading from the phone's GPS.
struct Fix: Equatable {
    var spot: Spot
    var time: Date
    /// How far off the reading may be, in meters. Below zero means the reading is no good.
    var accuracy: Double
    /// Meters a second, when the phone knows it.
    var speed: Double?
}

/// Turns GPS readings into a drive, and notices when the car has been parked for a while.
/// It knows nothing about the phone, so every rule here can be tested with made-up drives.
struct DriveTracker: Equatable {
    static let parkedLimit: TimeInterval = 20 * 60
    /// Moving less than this for the whole limit counts as parked. Creeping traffic moves further.
    static let parkedRadius = 75.0
    /// After stopping, this long still counts, for finding a space.
    static let parkingTime: TimeInterval = 3 * 60
    static let shortestDrive = 160.0

    struct Point: Equatable {
        var spot: Spot
        var time: Date
    }

    let started: Date
    private(set) var points: [Point] = []
    private(set) var meters = 0.0
    private var restSpot: Spot?
    private var restTime: Date

    init(started: Date) {
        self.started = started
        restTime = started
    }

    /// Rebuilds a drive from saved points, for carrying on after a stop. Pass `now` to give it a fresh 20 minutes.
    init(started: Date, points: [Point], now: Date? = nil) {
        self.init(started: started)
        for point in points { add(point) }
        if let now {
            restTime = now
            restSpot = self.points.last?.spot
        }
    }

    /// Returns the new point when the reading moved the drive along.
    @discardableResult
    mutating func take(_ fix: Fix) -> Point? {
        guard fix.accuracy >= 0, fix.accuracy <= 50, fix.time >= started.addingTimeInterval(-5) else { return nil }
        // Standing still. GPS drifts a little even then, and that isn't driving.
        if !points.isEmpty, let speed = fix.speed, speed >= 0, speed < 0.7 { return nil }
        let point = Point(spot: fix.spot, time: fix.time)
        if let last = points.last {
            let step = last.spot.meters(to: fix.spot), seconds = fix.time.timeIntervalSince(last.time)
            // A parked car seems to wander a few meters, and a bad reading can jump across town.
            guard seconds > 0, step >= max(8, fix.accuracy * 0.6), step / seconds < 90 else { return nil }
        }
        add(point)
        return point
    }

    private mutating func add(_ point: Point) {
        if let last = points.last { meters += last.spot.meters(to: point.spot) }
        points.append(point)
        if let rest = restSpot, rest.meters(to: point.spot) <= Self.parkedRadius { return }
        restSpot = point.spot
        restTime = max(point.time, started)
    }

    func hasParked(at now: Date) -> Bool { now.timeIntervalSince(restTime) >= Self.parkedLimit }

    /// The drive with the time spent parked at the end cut off.
    func endedWhereParked() -> DriveTracker {
        let limit = restTime.addingTimeInterval(Self.parkingTime)
        return DriveTracker(started: started, points: points.filter { $0.time <= limit })
    }

    var isTooShort: Bool { meters < Self.shortestDrive }
    var lastTime: Date { points.last?.time ?? started }
}

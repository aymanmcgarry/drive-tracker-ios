import Foundation

/// Keeps drives as files on the phone, one each. The drive being recorded is written down point by point,
/// so a dead battery loses a few seconds at most.
struct DriveFiles {
    let folder: URL

    private var drives: URL { folder.appendingPathComponent("drives", isDirectory: true) }
    private var current: URL { folder.appendingPathComponent("current.txt") }

    init(folder: URL) throws {
        self.folder = folder
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("drives"), withIntermediateDirectories: true)
    }

    func load() -> [Drive] {
        let files = ((try? FileManager.default.contentsOfDirectory(at: drives, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "json" }
        // The app waits for this while it opens, so every core of the phone reads a share.
        let share = 200
        var parts = [[Drive]](repeating: [], count: (files.count + share - 1) / share)
        parts.withUnsafeMutableBufferPointer { parts in
            nonisolated(unsafe) let parts = parts
            DispatchQueue.concurrentPerform(iterations: parts.count) { part in
                let reader = JSONDecoder()
                // A file that can't be read stays where it is, so a later update can still open it.
                parts[part] = files[part * share ..< min(files.count, (part + 1) * share)]
                    .compactMap { try? reader.decode(Drive.self, from: Data(contentsOf: $0)) }
            }
        }
        return parts.flatMap { $0 }
    }

    func save(_ drive: Drive) throws {
        var drive = drive
        drive.format = Drive.format
        try JSONEncoder().encode(drive).write(to: file(drive.id), options: .atomic)
    }
    func delete(_ id: UUID) throws { try FileManager.default.removeItem(at: file(id)) }
    private func file(_ id: UUID) -> URL { drives.appendingPathComponent(id.uuidString + ".json") }

    func deleteEverything() throws {
        for file in try FileManager.default.contentsOfDirectory(at: drives, includingPropertiesForKeys: nil) {
            try FileManager.default.removeItem(at: file)
        }
        dropCurrent()
    }

    // MARK: The drive being recorded

    /// The first line is the format and the start time. Every line after it is one point: time, latitude, longitude.
    func beginCurrent(_ tracker: DriveTracker) throws {
        let text = "\(Drive.format),\(tracker.started.timeIntervalSince1970)\n" + tracker.points.map(line).joined()
        try text.write(to: current, atomically: true, encoding: .utf8)
    }

    func addToCurrent(_ point: DriveTracker.Point) throws {
        let handle = try FileHandle(forWritingTo: current)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(line(point).utf8))
    }

    /// Reads back an unfinished drive. A half-written last line is skipped.
    func readCurrent() -> (started: Date, points: [DriveTracker.Point])? {
        guard let text = try? String(contentsOf: current, encoding: .utf8) else { return nil }
        let finished = text.hasSuffix("\n") ? text : text.split(separator: "\n", omittingEmptySubsequences: false).dropLast().joined(separator: "\n")
        let lines = finished.split(separator: "\n")
        guard let first = lines.first?.split(separator: ","), let start = first.last.flatMap({ Double($0) }) else { return nil }
        let points = lines.dropFirst().compactMap { line -> DriveTracker.Point? in
            let parts = line.split(separator: ",").compactMap { Double($0) }
            guard parts.count == 3 else { return nil }
            return .init(spot: Spot(latitude: parts[1], longitude: parts[2]), time: Date(timeIntervalSince1970: parts[0]))
        }
        return (Date(timeIntervalSince1970: start), points)
    }

    func dropCurrent() { try? FileManager.default.removeItem(at: current) }

    private func line(_ point: DriveTracker.Point) -> String {
        "\(point.time.timeIntervalSince1970),\(point.spot.latitude),\(point.spot.longitude)\n"
    }
}

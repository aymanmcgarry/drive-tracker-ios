import AppIntents
import Observation

/// The Lock Screen button. It opens the app, and the app starts recording.
struct StartDriveIntent: AppIntent {
    static let title: LocalizedStringResource = "Start a drive"
    static let description = IntentDescription("Opens Roadquilt and starts recording.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        StartRequest.shared.isWaiting = true
        return .result()
    }
}

/// For an automation when the phone leaves the car. The app doesn't have to open for this.
struct EndDriveIntent: AppIntent {
    static let title: LocalizedStringResource = "End drive"
    static let description = IntentDescription("Ends the drive and saves it.")

    @MainActor
    func perform() async throws -> some IntentResult {
        StartRequest.shared.end()
        return .result()
    }
}

/// How the buttons outside the app reach the app.
@MainActor
@Observable
final class StartRequest {
    static let shared = StartRequest()
    var isWaiting = false
    /// Set by the app. Does nothing when no drive is on.
    @ObservationIgnored var end: () -> Void = {}
}

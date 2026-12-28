import AppIntents

/// For an automation when the phone leaves the car. The app doesn't have to open for this.
/// Not among the shared files, so the Lock Screen button can't be given this one by mistake.
struct EndDriveIntent: AppIntent {
    static let title: LocalizedStringResource = "End drive"
    static let description = IntentDescription("Ends the drive and saves it.")

    @MainActor
    func perform() async throws -> some IntentResult {
        StartRequest.shared.end()
        return .result()
    }
}

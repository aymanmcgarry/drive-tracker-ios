import AppIntents

/// Puts both buttons in Apple's Shortcuts app and lets Siri press them.
struct DriveShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartDriveIntent(), phrases: ["Start a drive in \(.applicationName)", "Start \(.applicationName)"], shortTitle: "Start a drive", systemImageName: "road.lanes")
        AppShortcut(intent: EndDriveIntent(), phrases: ["End my drive in \(.applicationName)", "Stop \(.applicationName)"], shortTitle: "End drive", systemImageName: "flag.checkered")
    }
}

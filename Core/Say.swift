import Foundation

// Every sentence made in code goes through here, so it can be translated. Texts inside SwiftUI's own Text and Button are found by Xcode already.
#if canImport(Darwin)
func say(_ words: String.LocalizationValue) -> String { String(localized: words) }
/// "2 hours 14 minutes". Arabic puts an "and" in between, the others just a space.
func together(_ hours: String, _ minutes: String) -> String { String(localized: "hours and minutes", defaultValue: "\(hours) \(minutes)") }
#else
func say(_ words: String) -> String { words }
func together(_ hours: String, _ minutes: String) -> String { "\(hours) \(minutes)" }
#endif

import Foundation

// Every sentence made in code goes through here, so it can be translated. Texts inside SwiftUI's own Text and Button are found by Xcode already.
#if canImport(Darwin)
func say(_ words: String.LocalizationValue) -> String { String(localized: words) }
#else
func say(_ words: String) -> String { words }
#endif

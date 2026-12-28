import ActivityKit
import Foundation

/// What the Lock Screen card shows. Used by the app and by the widget part.
struct DriveActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var number: String
        var word: String
        /// The route as x, y, x, y between 0 and 1.
        var shape: [Double]

        var words: String { "\(number) \(word)" }
    }

    var started: Date
}

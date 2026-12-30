import Foundation

/// Apple's own page for changing or cancelling the plan. On iOS 27 it sometimes doesn't come, and nothing says so.
/// Then the next press goes to Apple's page in the browser. Nobody may be left without a way to cancel.
struct PlanPage: Equatable {
    static let patience: TimeInterval = 30

    var isOpen = false
    private var asked: Date?

    /// Asks for Apple's page. Says true when this is a second try, so the browser has to open.
    mutating func press(at now: Date = Date()) -> Bool {
        let isAgain = isOpen || asked.map { abs(now.timeIntervalSince($0)) < Self.patience } ?? false
        asked = isAgain ? nil : now
        isOpen = !isAgain
        return isAgain
    }
}

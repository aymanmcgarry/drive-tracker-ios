import Foundation

/// Where the person stands with the plan. What the app says about it is here too, so every case can be tested without a store.
enum PlanState: Equatable {
    case none
    case renews(Date)
    /// Cancelled, but paid until this day.
    case open(until: Date)
    /// Apple couldn't take the payment. During Apple's extra days everything stays open.
    case paymentFailed(stillOpen: Bool)
    case ended

    /// When the plan can next change without any news from Apple. A new month can arrive a little late, so a plan that renews gets a minute.
    func nextLook(extraDaysEnd: Date?) -> Date? {
        switch self {
        case .renews(let end): end + 60
        case .open(let end): end + 1
        case .paymentFailed(stillOpen: true): extraDaysEnd.map { $0 + 1 }
        case .paymentFailed(stillOpen: false), .ended, .none: nil
        }
    }

    /// Older drives are open and posters can be shared.
    var isPaid: Bool {
        switch self {
        case .renews, .open, .paymentFailed(stillOpen: true): true
        case .none, .paymentFailed(stillOpen: false), .ended: false
        }
    }

    /// There is something to manage at Apple, also when the payment failed.
    var isRunning: Bool {
        switch self {
        case .none, .ended: false
        case .renews, .open, .paymentFailed: true
        }
    }

    /// The line under "All Roads" in the settings.
    func note(locale: Locale = .autoupdatingCurrent, zone: TimeZone = .current) -> String {
        // Paid by the month, so in the calendar those months are from.
        func day(_ date: Date) -> String { date.formatted(Date.FormatStyle(locale: locale, calendar: Month.calendar(zone), timeZone: zone).month(.wide).day()) }
        return switch self {
        case .renews(let date): say("Renews \(day(date))")
        case .open(let date): say("Open until \(day(date))")
        case .paymentFailed: say("Your payment didn’t go through. Tap to fix it.")
        case .none, .ended: say("Free opens your latest 10 drives")
        }
    }
}

extension PlanState {
    /// The answer to "Restore purchase".
    var restoreNote: String { isPaid ? say("Your plan is running. Your older drives are open.") : say("No running plan was found for this Apple Account.") }
}

/// The yellow card above the list of drives. At most one, the most useful one.
enum MapCard: Equatable {
    case planRuns(drives: Int)
    case paymentFailed
    case planEnded(hasGray: Bool)
    case gray(count: Int, newest: String)
    case lockScreen

    static func pick(_ list: DriveList, plan: PlanState, justPaid: Bool, planJustEnded: Bool, knownGray: String, closedLockScreenTip: Bool) -> MapCard? {
        if justPaid { return .planRuns(drives: list.drives.count) }
        if plan == .paymentFailed(stillOpen: false) { return .paymentFailed }
        if planJustEnded { return .planEnded(hasGray: !list.gray.isEmpty) }
        if let newest = list.gray.first, newest.id.uuidString != knownGray { return .gray(count: list.gray.count, newest: newest.name) }
        return list.drives.isEmpty || closedLockScreenTip ? nil : .lockScreen
    }

    var words: String {
        switch self {
        case .planRuns(let count): count == 0 ? say("Your plan is running.") : say("All \(count) drives are open")
        case .paymentFailed: say("Your payment didn’t go through, so older drives are gray. Tap to fix it.")
        case .planEnded(let hasGray): hasGray ? say("Your plan ended. Older drives are gray again, and still saved.") : say("Your plan ended. All your drives are still saved.")
        case .gray(1, let newest): say("\(newest) turned gray. It’s saved, but free opens your latest\u{a0}10.")
        case .gray(let count, _): say("\(count) older drives are gray. They’re saved, but free opens your latest 10.")
        case .lockScreen: say("Start with one press. Add the Lock Screen button.")
        }
    }

    var symbol: String {
        switch self {
        case .planRuns: "checkmark"
        case .paymentFailed: "creditcard"
        case .planEnded, .gray: "road.lanes"
        case .lockScreen: "lock.fill"
        }
    }
}

/// What the price screen says about the person's own older drives.
extension DriveList {
    var olderTitle: String {
        switch gray.count {
        case 0: say("Every drive, however old")
        case 1: say("Your older drive")
        case let count: say("Your \(count) older drives")
        }
    }

    var olderNames: String {
        if gray.isEmpty { return say("Free opens your latest 10. The plan opens them all.") }
        if gray.count <= 3 { return gray.map(\.name).formatted(.list(type: .and)) }
        return say("\(gray[0].name), \(gray[1].name) and \(gray.count - 2) more")
    }

    var promise: String {
        switch gray.count {
        case 0: say("Free always opens your latest 10 drives. Older ones stay saved.")
        case 1: say("Free always opens your latest 10 drives. Your older one stays saved.")
        case let count: say("Free always opens your latest 10 drives. Your \(count) older ones stay saved.")
        }
    }
}

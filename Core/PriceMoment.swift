import Foundation

/// The price screen opens by itself once ever, after someone has seen their first finished drive.
/// Every other time, only a tap on something paid opens it.
enum PriceMoment {
    /// Right after a drive ends the car may still be moving, for example at a red light.
    static let pause: TimeInterval = 3 * 60

    static func isNow(alreadySeen: Bool, hasPlan: Bool, hasPrice: Bool, isRecording: Bool, driveEnded: Date, now: Date) -> Bool {
        !alreadySeen && !hasPlan && hasPrice && !isRecording && now.timeIntervalSince(driveEnded) >= pause
    }
}

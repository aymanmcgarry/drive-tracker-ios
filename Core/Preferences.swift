import Foundation
import Observation

/// The few choices the app remembers.
@Observable
final class Preferences {
    @ObservationIgnored private let store: UserDefaults

    var distance: Distance { didSet { store.set(distance.rawValue, forKey: "distance") } }
    var hidesEnds: Bool { didSet { store.set(hidesEnds, forKey: "hidesEnds") } }
    /// Set by "Look around first", so the map opens even without a drive.
    var lookedAround: Bool { didSet { store.set(lookedAround, forKey: "lookedAround") } }
    var closedLockScreenTip: Bool { didSet { store.set(closedLockScreenTip, forKey: "closedLockScreenTip") } }
    /// The newest gray drive the person has already been told about.
    var knownGray: String { didSet { store.set(knownGray, forKey: "knownGray") } }

    /// The person had the plan the last time the app looked. Used to say once that it ended.
    var hadPlan: Bool { didSet { store.set(hadPlan, forKey: "hadPlan") } }

    /// The price screen has been up, by itself or after a tap.
    var sawPrice: Bool { didSet { store.set(sawPrice, forKey: "sawPrice") } }

    init(_ store: UserDefaults = .standard) {
        self.store = store
        let usual: Distance = Locale.current.measurementSystem == .metric ? .kilometers : .miles
        distance = store.string(forKey: "distance").flatMap(Distance.init) ?? usual
        hidesEnds = store.object(forKey: "hidesEnds") as? Bool ?? true
        lookedAround = store.bool(forKey: "lookedAround")
        closedLockScreenTip = store.bool(forKey: "closedLockScreenTip")
        knownGray = store.string(forKey: "knownGray") ?? ""
        sawPrice = store.bool(forKey: "sawPrice")
        hadPlan = store.bool(forKey: "hadPlan")
    }
}

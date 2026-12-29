import ActivityKit
import Foundation

/// The miles on the Lock Screen while a drive is on.
@MainActor
final class LiveMiles {
    private var activity: Activity<DriveActivity>?
    private var shown: DriveActivity.ContentState?
    /// One after the other, so an older number can never arrive last.
    private var sending: Task<Void, Never>?

    func begin(_ tracker: DriveTracker, _ distance: Distance) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = state(tracker, distance)
        activity = try? .request(attributes: DriveActivity(started: tracker.started), content: .init(state: state, staleDate: nil))
        shown = state
    }

    /// Only when the number changes, so the phone isn't kept busy.
    func update(_ tracker: DriveTracker, _ distance: Distance) {
        guard let activity else { return }
        let state = state(tracker, distance)
        guard state.number != shown?.number else { return }
        shown = state
        sending = Task { [sending] in
            await sending?.value
            await activity.update(.init(state: state, staleDate: nil))
        }
    }

    func end() {
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    /// Takes away a card that a crash left behind.
    func clearLeftovers() {
        for old in Activity<DriveActivity>.activities { Task { await old.end(nil, dismissalPolicy: .immediate) } }
    }

    private func state(_ tracker: DriveTracker, _ distance: Distance) -> DriveActivity.ContentState {
        .init(number: distance.number(tracker.meters), word: distance.word, shape: RouteShape.points(tracker.points.map(\.spot)))
    }
}

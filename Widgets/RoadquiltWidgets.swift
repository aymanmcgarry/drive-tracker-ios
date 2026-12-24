import ActivityKit
import SwiftUI
import WidgetKit

@main
struct RoadquiltWidgets: WidgetBundle {
    var body: some Widget {
        DriveOnLockScreen()
        StartDriveButton()
    }
}

struct DriveOnLockScreen: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DriveActivity.self) { context in
            DriveSign(started: context.attributes.started, state: context.state)
                .activityBackgroundTint(.signBlue)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Logo(size: 34).padding(.leading, 6) }
                DynamicIslandExpandedRegion(.trailing) { DriveTimer(started: context.attributes.started).font(.road(18, .bold)).padding(.trailing, 6) }
                DynamicIslandExpandedRegion(.bottom) { Text("\(context.state.number) \(context.state.word)").font(.road(36)) }
            } compactLeading: {
                WindingRoad().stroke(Color.signYellow, lineWidth: 3).frame(width: 16, height: 18)
            } compactTrailing: {
                Text(context.state.number).font(.road(15)).foregroundStyle(Color.signYellow)
            } minimal: {
                WindingRoad().stroke(Color.signYellow, lineWidth: 3).frame(width: 16, height: 18)
            }
        }
        // The small one is for the car screen and the watch.
        .supplementalActivityFamilies([.small])
    }
}

/// The blue sign on the Lock Screen, and a small one for the car screen and the watch.
struct DriveSign: View {
    @Environment(\.activityFamily) private var family
    var started: Date
    var state: DriveActivity.ContentState

    var body: some View {
        if family == .small {
            HStack(spacing: 8) {
                Logo(size: 26)
                Text("\(state.number) \(state.word)").font(.road(22)).lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 4)
                DriveTimer(started: started).font(.road(15, .bold))
            }
            .foregroundStyle(.white).padding(10)
        } else {
            Sign(color: .signBlue, radius: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 10) {
                        Logo(size: 28)
                        Text("Recording your drive").font(.road(17, .bold))
                        Spacer(minLength: 8)
                        DriveTimer(started: started).font(.road(17, .bold))
                    }
                    HStack {
                        Text("\(state.number) \(state.word)").font(.road(40)).minimumScaleFactor(0.6).lineLimit(1)
                        Spacer(minLength: 12)
                        RouteShape(points: state.shape)
                            .stroke(.white, style: .init(lineWidth: 4, lineCap: .round, lineJoin: .round))
                            .padding(4).frame(width: 50, height: 50).accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 9)
            }
        }
    }
}

/// Counts up on its own, without the app doing anything.
struct DriveTimer: View {
    var started: Date

    var body: some View {
        Text(timerInterval: started...started.addingTimeInterval(24 * 3600), countsDown: false)
            .monospacedDigit().multilineTextAlignment(.trailing).frame(maxWidth: 84, alignment: .trailing)
    }
}

/// The button people can put on the Lock Screen or in Control Center.
struct StartDriveButton: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "app.roadquilt.start") {
            ControlWidgetButton(action: StartDriveIntent()) { Label("Start a drive", systemImage: "road.lanes") }
        }
        .displayName("Start a drive")
        .description("Opens Roadquilt and starts recording.")
    }
}

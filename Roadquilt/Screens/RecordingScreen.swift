import SwiftUI

struct RecordingScreen: View {
    @Environment(Model.self) private var model
    @State private var isEnding = false

    var body: some View {
        if let tracker = model.recorder.tracker {
            let path = tracker.points.map(\.spot), distance = model.preferences.distance
            MapAndSigns(map: .init(lines: [.init(id: Self.line, path: path)], car: path.last, canMove: false), lap: tracker.isTooShort ? 40 : 0) {
                if tracker.isTooShort {
                    Sign(color: .signGreen) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Recording").font(.road(52)).lineLimit(1).minimumScaleFactor(0.6)
                            Text("Put your phone away\nand drive.").font(.road(25, .bold)).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).padding(.vertical, 16)
                    }
                } else {
                    Sign(color: .signBlue) {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 14) {
                                Text(distance.number(tracker.meters)).font(.road(104)).monospacedDigit().contentTransition(.numericText())
                                Text(distance.word).font(.road(28))
                            }
                            .lineLimit(1).minimumScaleFactor(0.5)
                            TimelineView(.everyMinute) { moment in
                                Text(Clock.words(max(0, moment.date.timeIntervalSince(tracker.started)))).font(.road(24, .bold))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                    }
                    .padding(.top, 20)
                }
                if CommandLine.arguments.contains("-probe") { Text(verbatim: "PROBE got \(model.recorder.got) errors \(model.recorder.errors) plain \(model.recorder.plain.got) live \(model.recorder.live2) meters \(tracker.meters)") }
                Text("Lock your phone. It keeps recording.").note().padding(.vertical, 20)
                Button("End drive") { isEnding = true }.buttonStyle(.road(.signRed, .white, height: 70))
            }
            .sheet(isPresented: $isEnding) { EndSheet(tracker: tracker) }
            .sensoryFeedback(.start, trigger: tracker.started)
        }
    }

    private static let line = UUID()
}

/// One check, so a bump can't end a drive by mistake.
struct EndSheet: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    var tracker: DriveTracker
    @State private var height: CGFloat = 270

    var body: some View {
        let distance = model.preferences.distance
        VStack(alignment: .leading, spacing: 0) {
            Text(tracker.isTooShort ? "You have barely moved" : "End this drive?").font(.road(32)).minimumScaleFactor(0.7).padding(.horizontal, 6)
            Text(tracker.isTooShort ? "There is nothing to save yet." : "\(distance.number(tracker.meters)) \(distance.word), \(Clock.words(Date().timeIntervalSince(tracker.started)))")
                .font(.road(18, .semibold)).foregroundStyle(Color.quiet).padding(.horizontal, 6).padding(.top, 2).padding(.bottom, 20)
            Button(tracker.isTooShort ? "Stop without saving" : "End and save") {
                dismiss()
                if tracker.isTooShort { model.recorder.throwAway() } else { model.recorder.end() }
            }
            .buttonStyle(.road(.signRed, .white, height: 62))
            Button("Keep recording") { dismiss() }.buttonStyle(.road(.paper, .ink)).padding(.top, 10)
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 18).padding(.top, 28).padding(.bottom, 12)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .sheetLook(.white)
        .presentationCornerRadius(26)
    }
}

import SwiftUI

/// Decides which screen is up. There is only ever one.
struct RootView: View {
    @Environment(Model.self) private var model
    @Environment(\.scenePhase) private var phase
    @State private var hasClockOnTop = true

    var body: some View {
        Group {
            if model.recorder.isRecording {
                RecordingScreen()
            } else if model.recorder.isExplaining {
                WhyLocationScreen()
            } else if let problem = model.recorder.problem {
                LocationScreen(problem: problem)
            } else if let saved = model.saved, let drive = model.drive(saved.id) {
                SavedScreen(drive: drive, by: saved.by)
            } else if model.drives.isEmpty, !model.preferences.lookedAround {
                WelcomeScreen()
            } else {
                HomeScreen()
            }
        }
        .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.top > 0 } action: { hasClockOnTop = $0 }
        .environment(\.hasClockOnTop, hasClockOnTop)
        .task { await model.purchases.load() }
        .onChange(of: model.purchases.plan, initial: true) { model.notePlan() }
        .onChange(of: StartRequest.shared.isWaiting, initial: true) { _, isWaiting in
            guard isWaiting else { return }
            StartRequest.shared.isWaiting = false
            model.closeSaved()
            model.recorder.start()
        }
        .onChange(of: phase, initial: true) { _, phase in
            guard phase == .active else { return }
            model.recorder.checkParked()
            Task {
                await model.purchases.refresh()
                await model.nameDrives()
            }
        }
        .alert("Something went wrong", isPresented: .init(get: { model.trouble != nil }, set: { if !$0 { model.trouble = nil } })) {
            Button("OK") {}
        } message: { Text(model.trouble ?? "") }
    }
}

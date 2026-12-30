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
        .overlay(alignment: .bottom) { Text(verbatim: "LOG" + model.purchases.log).font(.system(size: 3)).allowsHitTesting(false) }
        .task { await model.purchases.probe() }
        .task { await model.purchases.load() }
        .onChange(of: model.purchases.plan, initial: true) { model.notePlan() }
        .onChange(of: StartRequest.shared.isWaiting, initial: true) { _, isWaiting in
            guard isWaiting else { return }
            StartRequest.shared.isWaiting = false
            model.closeSaved()
            model.recorder.start()
        }
        .onChange(of: phase, initial: true) { _, phase in
            model.purchases.note("phase \(phase)")
            guard phase == .active else { return }
            model.recorder.checkParked()
            Task {
                await model.purchases.refresh()
                await model.nameDrives()
            }
        }
        .task(id: model.trouble) { if let trouble = model.trouble { await tell(trouble) } }
    }

    /// An alert that belongs to this view stays away while a page lies on top, and that is where drives are renamed and deleted. So the page in front shows it.
    private func tell(_ trouble: String) async {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let alert = UIAlertController(title: say("Something went wrong"), message: trouble, preferredStyle: .alert)
        alert.addAction(.init(title: say("OK"), style: .default) { _ in model.trouble = nil })
        // OK ends this. Until then it keeps looking, because a page that closes takes the alert on it along.
        while !Task.isCancelled, model.trouble == trouble {
            try? await Task.sleep(for: .milliseconds(300))
            guard model.trouble == trouble, alert.presentingViewController == nil else { continue }
            var front = scene?.keyWindow?.rootViewController
            while let next = front?.presentedViewController { front = next }
            if let front, !(front is UIAlertController), !front.isBeingDismissed, !front.isBeingPresented {
                front.present(alert, animated: true)
            }
        }
    }
}

import SwiftUI

@main
struct RoadquiltApp: App {
    @State private var model: Model

    init() {
        let model = Model.make()
        StartRequest.shared.end = { model.recorder.throwAway() }
        _model = State(initialValue: model)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.light)
                .tint(.signBlue)
                .signLetters()
        }
    }
}

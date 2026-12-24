import SwiftUI

@main
struct RoadprintApp: App {
    @State private var model = Model.make()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.light)
                .tint(.signBlue)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }
}

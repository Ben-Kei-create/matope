import SwiftUI

@main
@MainActor
struct MATOPEApp: App {
    @State private var model: AppModel

    init() {
        FontRegistrar.registerBundledFonts()
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task { await model.start() }
        }
    }
}

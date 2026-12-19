import SwiftUI

@main
struct BMusicApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var app = AppModel.shared

    init() {
        AppModel.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(app.router)
                .tint(.brand)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                BMKit.persist()
            }
        }
    }
}

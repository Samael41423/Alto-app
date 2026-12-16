import SwiftUI

@main
struct AltoApp: App {
    @StateObject private var alto = AltoSession()
    @StateObject private var launcher = AltoLauncher.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(alto)
                .onChange(of: scenePhase) { _, phase in
                    alto.setActive(phase == .active)
                }
                .onReceive(launcher.$pending) { pending in
                    // « Dis Siri, Alto » ou le bouton Action ouvrent Alto en mode écoute.
                    guard pending else { return }
                    launcher.pending = false
                    alto.open(listening: true)
                }
        }
    }
}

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
                // Aperçu du sélecteur d'apps : on masque l'écran (réponses, réglages) quand l'app n'est pas au premier plan.
                .overlay {
                    if scenePhase != .active && !DemoMode.isOn {
                        ZStack {
                            Theme.paper.ignoresSafeArea()
                            Text("ALTO").font(Theme.font(15, .bold)).tracking(6).foregroundStyle(Theme.ink)
                        }
                    }
                }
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

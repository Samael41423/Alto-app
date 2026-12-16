import AppIntents
import SwiftUI
import UIKit

/// Pont entre Siri / le bouton Action et l'app.
@MainActor
final class AltoLauncher: ObservableObject {
    static let shared = AltoLauncher()
    @Published var pending = false
    func request() { pending = true }
}

/// « Dis Siri, Alto » : ouvre l'app directement en mode écoute.
struct TalkToAltoIntent: AppIntent {
    static var title: LocalizedStringResource = "Parler à Alto"
    static var description = IntentDescription("Ouvre Alto et commence à écouter.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AltoLauncher.shared.request()
        return .result()
    }
}

/// « Dis Siri, demande à Alto » : marche téléphone verrouillé, dans la poche, avec des écouteurs.
/// Siri te demande ta question, Alto répond (lu par Siri), sans ouvrir l'app.
struct AskAltoIntent: AppIntent {
    static var title: LocalizedStringResource = "Demander à Alto"
    static var description = IntentDescription("Pose une question à Alto sans ouvrir l'app.")
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Question", requestValueDialog: IntentDialog("Je t'écoute."))
    var question: String

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let locked = await MainActor.run { !UIApplication.shared.isProtectedDataAvailable }
        if locked && !AppSettings.shared.lockedSiri {
            let msg = "Déverrouille ton iPhone pour parler à Alto."
            return .result(value: msg, dialog: IntentDialog(stringLiteral: msg))
        }
        let answer: String
        do { answer = try await AltoQuick.answer(question, locked: locked) }
        catch { answer = "Petite panne. \(error.localizedDescription)" }
        return .result(value: answer, dialog: IntentDialog(stringLiteral: answer))
    }
}

struct AltoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TalkToAltoIntent(),
            phrases: [
                "\(.applicationName)",
                "Parler à \(.applicationName)",
                "Ouvre \(.applicationName)",
            ],
            shortTitle: "Parler à Alto",
            systemImageName: "waveform"
        )
        AppShortcut(
            intent: AskAltoIntent(),
            phrases: [
                "Demande à \(.applicationName)",
                "Question pour \(.applicationName)",
            ],
            shortTitle: "Demander à Alto",
            systemImageName: "airpods"
        )
    }
}

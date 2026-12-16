import Foundation

/// Mode démo, seulement pour les captures d'écran prises dans le simulateur.
/// Lancé avec l'argument « -demo menu | alto | ecoute | reglages ».
enum DemoMode {
    static var isOn: Bool { screen != nil }

    static var screen: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-demo"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    /// Remplit le compteur avec un mois réaliste (environ 20 demandes par jour).
    static func fillUsage() {
        let m = UsageMeter.shared
        m.resetCurrentMonth()
        let haiku = AIModel.haiku.rawValue, opus = AIModel.opus.rawValue
        for _ in 0..<214 {
            m.record(model: haiku, usage: ["input_tokens": 2600, "output_tokens": 140,
                                           "cache_read_input_tokens": 1800], category: .alto)
        }
        for _ in 0..<11 {
            m.record(model: haiku, usage: ["input_tokens": 9000, "output_tokens": 260,
                                           "server_tool_use": ["web_search_requests": 2]], category: .briefing)
        }
        for _ in 0..<38 {
            m.record(model: haiku, usage: ["input_tokens": 7000, "output_tokens": 180,
                                           "server_tool_use": ["web_search_requests": 1]], category: .alto)
        }
        for _ in 0..<4 {
            m.record(model: opus, usage: ["input_tokens": 3500, "output_tokens": 4200], category: .devoirs)
        }
    }
}

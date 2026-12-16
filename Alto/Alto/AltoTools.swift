import Foundation

/// Une action qu'Alto peut faire dans l'app (équivalent de altoRegister du prototype web).
/// Règles : nom snake_case français unique, retour court, throw si introuvable,
/// demander confirme:true pour une suppression ou une modification importante.
struct AltoTool {
    let name: String
    let description: String
    let schema: [String: Any]
    let run: ([String: Any]) async throws -> String
    /// true = touche à tes données (agenda, mails, devoirs…) : jamais utilisable iPhone verrouillé.
    var personal: Bool = false

    var definition: [String: Any] {
        ["name": name, "description": description, "input_schema": schema]
    }
}

struct AltoToolError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Registre : chaque module ajoute ses outils ici.
enum AltoRegistry {
    static var tools: [AltoTool] {
        [dateHeure]
        // Étape 2 : + agenda (EventKit), rappels (notifications). Étape 3 : réseaux, devoirs. Étape 4 : cinéma.
    }

    /// Outils exécutés par Anthropic (pas par l'app).
    static func serverTools(_ s: AppSettings) -> [[String: Any]] {
        let city = s.workCity.trimmingCharacters(in: .whitespaces)
        var loc: [String: Any] = ["type": "approximate", "country": "CH", "timezone": "Europe/Zurich"]
        if !city.isEmpty { loc["city"] = city }
        return [["type": "web_search_20260318", "name": "web_search", "max_uses": 3, "user_location": loc]]
    }

    static func run(_ name: String, _ input: [String: Any]) async throws -> String {
        guard let tool = tools.first(where: { $0.name == name }) else {
            throw AltoToolError(message: "Outil inconnu : \(name)")
        }
        return try await tool.run(input)
    }

    static let dateHeure = AltoTool(
        name: "date_heure",
        description: "Donne la date et l'heure actuelles en Suisse.",
        schema: ["type": "object", "properties": [String: Any](), "additionalProperties": false],
        run: { _ in
            let f = DateFormatter()
            f.locale = Locale(identifier: "fr_CH")
            f.timeZone = TimeZone(identifier: "Europe/Zurich")
            f.dateFormat = "EEEE d MMMM yyyy, HH:mm"
            return f.string(from: .now)
        })
}

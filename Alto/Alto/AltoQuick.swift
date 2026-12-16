import Foundation

/// Réponse en une fois, sans ouvrir l'app (pour Siri, téléphone verrouillé dans la poche).
enum AltoQuick {
    static func answer(_ question: String, locked: Bool) async throws -> String {
        let s = AppSettings.shared
        let client = ClaudeClient()
        let model = s.altoModel.rawValue
        let question = String(question.prefix(2000))
        // iPhone verrouillé : aucun outil qui touche à tes données personnelles.
        let allowed = AltoRegistry.tools.filter { !(locked && $0.personal) }
        let allowedNames = Set(allowed.map(\.name))
        let tools = allowed.map(\.definition) + (s.webSearch ? AltoRegistry.serverTools(s) : [])
        var messages: [ClaudeClient.JSON] = [["role": "user", "content": question]]
        for _ in 0..<6 {
            let resp = try await client.send(model: model, system: AltoPrompt.system(s), messages: messages,
                                             tools: tools, effort: "low", maxTokens: 1500)
            if let usage = resp["usage"] as? [String: Any] {
                UsageMeter.shared.record(model: model, usage: usage, category: .alto)
            }
            let content = resp["content"] as? [ClaudeClient.JSON] ?? []
            messages.append(["role": "assistant", "content": content])
            switch resp["stop_reason"] as? String ?? "" {
            case "tool_use":
                var results: [ClaudeClient.JSON] = []
                for block in content where block["type"] as? String == "tool_use" {
                    let id = block["id"] as? String ?? ""
                    guard allowedNames.contains(block["name"] as? String ?? "") else {
                        results.append(["type": "tool_result", "tool_use_id": id,
                                        "content": "Action indisponible : l'iPhone est verrouillé.", "is_error": true])
                        continue
                    }
                    do {
                        let out = try await AltoRegistry.run(block["name"] as? String ?? "",
                                                             block["input"] as? [String: Any] ?? [:])
                        results.append(["type": "tool_result", "tool_use_id": id, "content": out])
                    } catch {
                        results.append(["type": "tool_result", "tool_use_id": id,
                                        "content": error.localizedDescription, "is_error": true])
                    }
                }
                messages.append(["role": "user", "content": results])
            case "pause_turn":
                continue
            case "refusal":
                return "Je ne peux pas t'aider pour ça."
            default:
                let text = content.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
                    .joined(separator: " ")
                return AltoSession.speakable(text).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return "J'ai fait trop d'étapes, redemande-moi plus simplement."
    }
}

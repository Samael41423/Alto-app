import Foundation

/// Appel direct à l'API Claude (Messages API) en HTTP, avec streaming :
/// le texte arrive mot par mot, Alto peut commencer à parler avant la fin de la réponse.
/// Les blocs de contenu restent en JSON brut pour être renvoyés tels quels à l'API.
struct ClaudeClient {
    typealias JSON = [String: Any]

    enum Failure: LocalizedError {
        case noKey, budget, http(Int, String), badResponse
        var errorDescription: String? {
            switch self {
            case .noKey: return "Ajoute ta clé API dans les réglages."
            case .budget: return "Plafond du mois atteint. Tu peux le relever dans les réglages."
            case .http(401, _): return "La clé API est refusée. Vérifie-la dans les réglages."
            case .http(429, _): return "Trop de demandes d'un coup, réessaie dans un instant."
            case .http(529, _): return "Les serveurs de Claude sont surchargés, réessaie dans un instant."
            case .http(let code, let msg): return "Erreur \(code) : \(msg)"
            case .badResponse: return "Réponse illisible."
            }
        }
    }

    var apiKey: String? { Keychain.get(Keychain.apiKeyName) }

    /// Session réseau sans aucune trace sur le disque : ni cache, ni cookies, ni identifiants.
    /// Les questions et réponses ne restent jamais dans les fichiers de l'iPhone.
    static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.urlCache = nil
        c.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.urlCredentialStorage = nil
        c.tlsMinimumSupportedProtocolVersion = .TLSv12
        c.waitsForConnectivity = false
        return URLSession(configuration: c)
    }()

    /// Seul serveur autorisé : celui d'Anthropic, en HTTPS.
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    private func request(_ body: JSON) throws -> URLRequest {
        guard let key = apiKey, !key.isEmpty else { throw Failure.noKey }
        let s = AppSettings.shared
        if s.budgetHardStop, UsageMeter.shared.current.total >= s.budgetUSD { throw Failure.budget }
        var req = URLRequest(url: Self.endpoint)
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return req
    }

    private func body(model: String, system: String, messages: [JSON], tools: [JSON],
                      effort: String, maxTokens: Int, stream: Bool) -> JSON {
        var b: JSON = [
            "model": model,
            "max_tokens": maxTokens,
            "system": system,
            "messages": messages,
            "output_config": ["effort": effort],
            "cache_control": ["type": "ephemeral"], // cache du début de conversation : plus rapide, moins cher
        ]
        if stream { b["stream"] = true }
        if !tools.isEmpty { b["tools"] = tools }
        return b
    }

    /// Requête simple (sans streaming), pour les tests.
    func send(model: String, system: String, messages: [JSON], tools: [JSON] = [],
              effort: String = "low", maxTokens: Int = 2048) async throws -> JSON {
        let req = try request(body(model: model, system: system, messages: messages, tools: tools,
                                   effort: effort, maxTokens: maxTokens, stream: false))
        let (data, resp) = try await Self.session.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard let json = try JSONSerialization.jsonObject(with: data) as? JSON else { throw Failure.badResponse }
        guard code == 200 else {
            throw Failure.http(code, (json["error"] as? JSON)?["message"] as? String ?? "inconnue")
        }
        return json
    }

    /// Requête en streaming. `onText` reçoit chaque morceau de texte dès qu'il arrive.
    /// Renvoie le message complet (content, stop_reason, usage), comme une réponse normale.
    func stream(model: String, system: String, messages: [JSON], tools: [JSON],
                effort: String = "low", maxTokens: Int = 2048,
                onText: @escaping (String) -> Void) async throws -> JSON {
        let req = try request(body(model: model, system: system, messages: messages, tools: tools,
                                   effort: effort, maxTokens: maxTokens, stream: true))
        let (bytes, resp) = try await Self.session.bytes(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            var data = Data()
            for try await b in bytes { data.append(b) }
            let json = (try? JSONSerialization.jsonObject(with: data)) as? JSON
            throw Failure.http(code, (json?["error"] as? JSON)?["message"] as? String ?? "inconnue")
        }

        var message: JSON = [:]
        var usage: JSON = [:]
        var blocks: [Int: JSON] = [:]
        var partialJSON: [Int: String] = [:]

        func mergeUsage(_ u: JSON?) {
            guard let u else { return }
            for (k, v) in u {
                if let n = v as? NSNumber, let old = usage[k] as? NSNumber {
                    usage[k] = max(n.intValue, old.intValue)
                } else if !(v is NSNull) {
                    usage[k] = v
                }
            }
        }

        for try await line in bytes.lines {
            try Task.checkCancellation()
            guard line.hasPrefix("data:") else { continue }
            let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            guard let ev = (try? JSONSerialization.jsonObject(with: Data(payload.utf8))) as? JSON,
                  let type = ev["type"] as? String else { continue }
            let idx = ev["index"] as? Int ?? 0

            switch type {
            case "message_start":
                message = ev["message"] as? JSON ?? [:]
                mergeUsage(message["usage"] as? JSON)
            case "content_block_start":
                blocks[idx] = Self.clean(ev["content_block"] as? JSON ?? [:])
            case "content_block_delta":
                guard let delta = ev["delta"] as? JSON, var block = blocks[idx] else { continue }
                switch delta["type"] as? String {
                case "text_delta":
                    let t = delta["text"] as? String ?? ""
                    block["text"] = (block["text"] as? String ?? "") + t
                    onText(t)
                case "input_json_delta":
                    partialJSON[idx, default: ""] += delta["partial_json"] as? String ?? ""
                case "thinking_delta":
                    block["thinking"] = (block["thinking"] as? String ?? "") + (delta["thinking"] as? String ?? "")
                case "signature_delta":
                    block["signature"] = delta["signature"] as? String ?? ""
                case "citations_delta":
                    if let c = delta["citation"] {
                        block["citations"] = (block["citations"] as? [Any] ?? []) + [c]
                    }
                default: break
                }
                blocks[idx] = block
            case "content_block_stop":
                if let pj = partialJSON[idx], var block = blocks[idx] {
                    block["input"] = pj.isEmpty ? JSON() : ((try? JSONSerialization.jsonObject(with: Data(pj.utf8))) ?? JSON())
                    blocks[idx] = block
                }
            case "message_delta":
                if let d = ev["delta"] as? JSON {
                    for (k, v) in d where !(v is NSNull) { message[k] = v }
                }
                mergeUsage(ev["usage"] as? JSON)
            case "error":
                let e = ev["error"] as? JSON
                throw Failure.http(0, e?["message"] as? String ?? "erreur de flux")
            default: break
            }
        }

        message["content"] = blocks.keys.sorted().compactMap { blocks[$0] }
        message["usage"] = usage
        return message
    }

    /// Retire les valeurs nulles avant de renvoyer un bloc à l'API.
    private static func clean(_ j: JSON) -> JSON { j.filter { !($0.value is NSNull) } }
}

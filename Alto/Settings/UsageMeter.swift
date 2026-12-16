import Foundation

/// Compteur de dépense IA, calculé à partir de l'usage que l'API renvoie à chaque réponse.
/// C'est une estimation : le montant exact est sur console.anthropic.com.
final class UsageMeter: ObservableObject {
    static let shared = UsageMeter()

    enum Category: String, CaseIterable, Codable, Identifiable {
        case alto, recherche, briefing, devoirs, tests
        var id: String { rawValue }
        var label: String {
            switch self {
            case .alto: return "Conversations avec Alto"
            case .recherche: return "Recherches web"
            case .briefing: return "Briefings du matin"
            case .devoirs: return "Devoirs"
            case .tests: return "Tests de la clé"
            }
        }
    }

    struct Line: Codable { var cost: Double = 0; var count: Int = 0; var inTok: Int = 0; var outTok: Int = 0 }
    struct Month: Codable { var lines: [String: Line] = [:]; var alerted = false
        var total: Double { lines.values.reduce(0) { $0 + $1.cost } }
        var requests: Int { lines.values.reduce(0) { $0 + $1.count } }
    }

    @Published private(set) var months: [String: Month] = [:]
    private let key = "usage.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let m = try? JSONDecoder().decode([String: Month].self, from: data) { months = m }
    }

    static func monthKey(_ date: Date = .now) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents(in: TimeZone(identifier: "Europe/Zurich")!, from: date)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }

    var current: Month { months[Self.monthKey()] ?? Month() }
    var previous: Month? {
        let prev = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
        return months[Self.monthKey(prev)]
    }

    /// Prix publics en USD par million de jetons (entrée, sortie).
    static func price(_ model: String) -> (input: Double, output: Double) {
        if model.contains("opus") { return (4, 20) }
        if model.contains("sonnet") { return (2, 10) }
        return (0.10, 0.50) // haiku 5.5
    }
    static let webSearchCost = 0.01 // 10 USD pour 1 000 recherches

    /// Enregistre une réponse. Renvoie true si le plafond vient d'être dépassé.
    @discardableResult
    func record(model: String, usage: [String: Any], category: Category) -> Bool {
        func n(_ k: String) -> Int { (usage[k] as? NSNumber)?.intValue ?? 0 }
        let p = Self.price(model)
        let input = n("input_tokens"), output = n("output_tokens")
        let cacheWrite = n("cache_creation_input_tokens"), cacheRead = n("cache_read_input_tokens")
        let tokenCost = (Double(input) * p.input + Double(cacheWrite) * p.input * 1.25
                         + Double(cacheRead) * p.input * 0.1 + Double(output) * p.output) / 1_000_000
        let searches = ((usage["server_tool_use"] as? [String: Any])?["web_search_requests"] as? NSNumber)?.intValue ?? 0

        let mk = Self.monthKey()
        var month = months[mk] ?? Month()
        var line = month.lines[category.rawValue] ?? Line()
        line.cost += tokenCost
        line.count += 1
        line.inTok += input + cacheWrite + cacheRead
        line.outTok += output
        month.lines[category.rawValue] = line
        if searches > 0 {
            var s = month.lines[Category.recherche.rawValue] ?? Line()
            s.cost += Double(searches) * Self.webSearchCost
            s.count += searches
            month.lines[Category.recherche.rawValue] = s
        }
        var crossed = false
        let s = AppSettings.shared
        if s.budgetAlert, !month.alerted, month.total >= s.budgetUSD {
            month.alerted = true
            crossed = true
        }
        months[mk] = month
        save()
        return crossed
    }

    func resetCurrentMonth() {
        months[Self.monthKey()] = Month()
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(months) { UserDefaults.standard.set(data, forKey: key) }
    }
}

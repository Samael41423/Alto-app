import SwiftUI
import UIKit

/// Cerveau d'Alto, réglé pour le débit d'une vraie conversation :
/// micro → Claude en streaming → la voix démarre dès la 1re phrase → Alto réécoute tout de suite.
/// Tu peux le couper en parlant par-dessus.
/// Pas d'historique enregistré (choix de conception) : la conversation vit tant que l'app est ouverte.
@MainActor
final class AltoSession: ObservableObject {
    enum Phase { case idle, listening, thinking, speaking }

    @Published var isOpen = false
    @Published var phase: Phase = .idle
    @Published var subtitle = ""
    @Published var heard = ""

    let listener = SpeechListener()
    private let voice = VoiceOut()
    private let client = ClaudeClient()
    private let settings = AppSettings.shared
    private var messages: [ClaudeClient.JSON] = []
    private var permissionsOK = false
    private var current: Task<Void, Never>?
    private var sentenceBuffer = ""
    private var bargedIn = false

    // MARK: prompt

    private var system: String { AltoPrompt.system(settings) }

    private var tools: [ClaudeClient.JSON] {
        AltoRegistry.tools.map(\.definition) + (settings.webSearch ? AltoRegistry.serverTools(settings) : [])
    }

    // MARK: ouverture

    func open(listening: Bool) {
        isOpen = true
        if shouldBrief() {
            settings.lastBriefingDay = Self.today()
            run("Mon briefing", category: .briefing)
        } else if listening {
            Task { await listen() }
        }
    }

    /// Pour les captures d'écran (simulateur) : affiche Alto sans micro ni réseau.
    func demo(listening: Bool) {
        isOpen = true
        if listening {
            phase = .listening
            listener.partial = "Il fait quel temps à Lausanne ce soir ?"
            listener.level = 0.55
        } else {
            phase = .speaking
            heard = "Il fait quel temps à Lausanne ce soir ?"
            subtitle = "Ce soir à Lausanne, ciel dégagé et 2 degrés. Prends une veste, ça descend vers moins 3 cette nuit."
        }
    }

    func close() {
        current?.cancel()
        listener.stop()
        voice.stop()
        phase = .idle
        isOpen = false
        Task { await startWake() }
    }

    private func shouldBrief() -> Bool {
        guard settings.autoBriefing, settings.lastBriefingDay != Self.today() else { return false }
        let h = Calendar.current.component(.hour, from: .now)
        return (4..<12).contains(h) && client.apiKey != nil
    }

    static func today() -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: .now)
    }

    /// Toucher les anneaux : parler, ou interrompre Alto.
    func tapOrb() {
        haptic(.light)
        switch phase {
        case .listening:
            listener.stop(); phase = .idle
        case .speaking, .thinking:
            current?.cancel(); voice.stop()
            Task { await listen() }
        case .idle:
            Task { await listen() }
        }
    }

    // MARK: mot d'éveil « Alto »

    private var wakeHeard = false
    private var appActive = true

    /// App au premier plan ou non (le micro ne tourne jamais en arrière-plan).
    func setActive(_ active: Bool) {
        appActive = active
        if active { Task { await startWake() } }
        else if !isOpen && !settings.backgroundWake { listener.stop() }
    }

    /// Écoute discrète tant qu'Alto est fermé : dire « Alto… » l'ouvre directement.
    func startWake() async {
        guard settings.wakeWord, appActive || settings.backgroundWake, !isOpen, phase == .idle, DemoMode.screen == nil else { return }
        guard await ensurePermissions() else { return }
        guard !isOpen, phase == .idle else { return }
        wakeHeard = false
        do {
            try listener.start(silence: settings.reactivity.silence, waitFirst: 50,
                               onPartial: { [weak self] text in
                                   Task { @MainActor in self?.wakePartial(text) }
                               },
                               onFinal: { [weak self] text in
                                   Task { @MainActor in self?.wakeFinal(text) }
                               })
        } catch {
            // Micro indisponible (appel en cours…) : on réessaie plus tard.
            try? await Task.sleep(for: .seconds(5))
            await startWake()
        }
    }

    private func wakePartial(_ text: String) {
        guard !wakeHeard, Self.afterWakeWord(text) != nil else { return }
        wakeHeard = true
        haptic(.medium)
        isOpen = true
        phase = .listening
    }

    private func wakeFinal(_ text: String) {
        guard wakeHeard, let question = Self.afterWakeWord(text) else {
            if !isOpen && phase == .idle { Task { await startWake() } } // rien entendu : on recommence
            return
        }
        wakeHeard = false
        if question.split(separator: " ").count >= 2 {
            run(question, category: .alto)        // « Alto, il fait quel temps ? »
        } else {
            Task { await listen() }               // « Alto ? » : il attend ta question
        }
    }

    /// Texte dit après « Alto », ou nil si « Alto » n'a pas été prononcé.
    static func afterWakeWord(_ text: String) -> String? {
        let lower = text.lowercased()
        let names = ["alto", "alteau", "altho"]
        for n in names {
            if let r = lower.range(of: "\\b\(n)\\b", options: [.regularExpression, .backwards]) {
                let rest = text[r.upperBound...]
                return rest.trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.whitespaces))
            }
        }
        return nil
    }

    // MARK: écoute

    private func ensurePermissions() async -> Bool {
        if permissionsOK { return true }
        permissionsOK = await SpeechListener.requestPermissions()
        if !permissionsOK { subtitle = "Autorise le micro et la reconnaissance vocale dans Réglages > Alto." }
        return permissionsOK
    }

    func listen() async {
        guard await ensurePermissions() else { return }
        voice.stop()
        heard = ""
        phase = .listening
        do {
            try listener.start(silence: settings.reactivity.silence) { [weak self] text in
                Task { @MainActor in
                    guard let self else { return }
                    if text.isEmpty {
                        self.phase = .idle
                        if !self.isOpen { await self.startWake() }
                    } else { self.run(text, category: .alto) }
                }
            }
        } catch {
            phase = .idle
            subtitle = error.localizedDescription
        }
    }

    /// Pendant qu'Alto parle : on écoute en fond pour pouvoir le couper.
    private func listenForBargeIn() {
        guard settings.bargeIn, permissionsOK else { return }
        bargedIn = false
        try? listener.start(silence: settings.reactivity.silence, waitFirst: 120,
                            onPartial: { [weak self] text in
                                Task { @MainActor in self?.checkBargeIn(text) }
                            },
                            onFinal: { [weak self] text in
                                Task { @MainActor in
                                    guard let self, self.bargedIn, !text.isEmpty else { return }
                                    self.run(text, category: .alto)
                                }
                            })
    }

    private func checkBargeIn(_ text: String) {
        guard phase == .speaking || phase == .thinking, !bargedIn else { return }
        // On ignore ce qui ressemble à l'écho de la voix d'Alto.
        let spoken = Set(Self.words(voice.recentSpeech))
        let said = Self.words(text)
        let mine = said.filter { !spoken.contains($0) }
        guard said.count >= 2, mine.count >= 2, Double(mine.count) / Double(said.count) > 0.5 else { return }
        bargedIn = true
        current?.cancel()
        voice.stop()
        haptic(.soft)
        phase = .listening
    }

    private static func words(_ s: String) -> [String] {
        s.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { $0.count > 1 }
    }

    // MARK: question → réponse

    func typed(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        listener.stop()
        run(t, category: .alto)
    }

    private func run(_ text: String, category: UsageMeter.Category) {
        current?.cancel()
        current = Task { await ask(text, category: category) }
    }

    private func ask(_ text: String, category: UsageMeter.Category) async {
        phase = .thinking
        heard = text
        subtitle = ""
        sentenceBuffer = ""
        messages.append(["role": "user", "content": text])

        voice.begin(onStart: { [weak self] in
            Task { @MainActor in
                guard let self, self.phase == .thinking else { return }
                self.phase = .speaking
            }
        }, onDone: { [weak self] in
            Task { @MainActor in self?.finishedSpeaking() }
        })
        listenForBargeIn()

        do {
            try await runLoop(category: category)
            flushSentence(final: true)
            voice.end()
        } catch is CancellationError {
            return
        } catch let e as URLError where e.code == .cancelled {
            return
        } catch {
            if Task.isCancelled { return }
            // On retire l'échange raté pour garder une conversation valide.
            while let last = messages.last, !(last["role"] as? String == "user" && last["content"] is String) {
                messages.removeLast()
            }
            if !messages.isEmpty { messages.removeLast() }
            let msg = "Petite panne. \(error.localizedDescription)"
            subtitle = msg
            voice.enqueue(msg)
            voice.end()
        }
    }

    private func runLoop(category: UsageMeter.Category) async throws {
        let model = settings.altoModel.rawValue
        for _ in 0..<8 {
            let resp = try await client.stream(model: model, system: system, messages: messages,
                                               tools: tools, effort: "low", maxTokens: 1500) { [weak self] delta in
                Task { @MainActor in self?.received(delta) }
            }
            try Task.checkCancellation()
            if let usage = resp["usage"] as? [String: Any],
               UsageMeter.shared.record(model: model, usage: usage, category: category) {
                budgetWarning()
            }
            let content = resp["content"] as? [ClaudeClient.JSON] ?? []
            let stop = resp["stop_reason"] as? String ?? ""
            messages.append(["role": "assistant", "content": content])

            switch stop {
            case "tool_use":
                flushSentence(final: true)
                var results: [ClaudeClient.JSON] = []
                for block in content where block["type"] as? String == "tool_use" {
                    let id = block["id"] as? String ?? ""
                    let name = block["name"] as? String ?? ""
                    let input = block["input"] as? [String: Any] ?? [:]
                    do {
                        let out = try await AltoRegistry.run(name, input)
                        results.append(["type": "tool_result", "tool_use_id": id, "content": out])
                    } catch {
                        results.append(["type": "tool_result", "tool_use_id": id,
                                        "content": error.localizedDescription, "is_error": true])
                    }
                }
                messages.append(["role": "user", "content": results])
            case "pause_turn":
                continue // recherche web longue : on relance pour que Claude termine
            case "refusal":
                received("Je ne peux pas t'aider pour ça.")
                return
            default:
                return
            }
        }
    }

    /// Texte qui arrive en direct : affiché tout de suite, lu phrase par phrase.
    private func received(_ delta: String) {
        guard phase == .thinking || phase == .speaking else { return }
        let clean = Self.speakable(delta)
        if settings.showSubtitles { subtitle += clean }
        sentenceBuffer += clean
        flushSentence(final: false)
    }

    /// Envoie à la voix chaque phrase complète ; une longue phrase est coupée à la virgule.
    private func flushSentence(final: Bool) {
        while let cut = Self.sentenceEnd(in: sentenceBuffer) {
            let sentence = String(sentenceBuffer[..<cut])
            sentenceBuffer = String(sentenceBuffer[cut...])
            voice.enqueue(sentence)
        }
        if final {
            voice.enqueue(sentenceBuffer)
            sentenceBuffer = ""
        }
    }

    private static func sentenceEnd(in s: String) -> String.Index? {
        let enders: Set<Character> = [".", "!", "?", "…", ";", ":"]
        var i = s.startIndex
        var count = 0
        while i < s.endIndex {
            let c = s[i]
            let next = s.index(after: i)
            count += 1
            if enders.contains(c), next < s.endIndex, s[next].isWhitespace { return next }
            if c == ",", count > 70, next < s.endIndex, s[next].isWhitespace { return next }
            if c == "\n" { return next }
            i = next
        }
        return nil
    }

    private func finishedSpeaking() {
        guard phase == .speaking || phase == .thinking else { return }
        if bargedIn { return } // tu as déjà repris la parole
        listener.stop()
        phase = .idle
        if settings.handsFree && isOpen { Task { await listen() } }
        else if !isOpen { Task { await startWake() } }
    }

    private func budgetWarning() {
        let txt = String(format: "Au fait, tu as dépassé ton plafond de %.0f dollars ce mois-ci.", settings.budgetUSD)
        voice.enqueue(txt)
    }

    /// Retire le markdown éventuel avant de lire à voix haute.
    nonisolated static func speakable(_ s: String) -> String {
        var t = s
        for mark in ["**", "__", "#", "`", "*"] { t = t.replacingOccurrences(of: mark, with: "") }
        return t
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard settings.haptics else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

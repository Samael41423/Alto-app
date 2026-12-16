import AVFoundation

/// Voix d'Alto. En natif, les voix téléchargées dans
/// Réglages > Accessibilité > Contenu énoncé > Voix (Thomas Premium compris) sont accessibles.
/// Les phrases sont mises en file : Alto commence à parler pendant que la suite arrive.
final class VoiceOut: NSObject, AVSpeechSynthesizerDelegate {
    private let synth = AVSpeechSynthesizer()
    private var live = Set<ObjectIdentifier>()
    private var ended = true
    private var onDone: (() -> Void)?
    private var onStart: (() -> Void)?
    /// Ce qu'Alto a dit récemment (sert à ne pas confondre l'écho de sa voix avec la tienne).
    private(set) var recentSpeech = ""

    override init() {
        super.init()
        synth.delegate = self
    }

    // MARK: voix disponibles

    /// Liste mise en cache : la demander à iOS est lent.
    private static var cache: [AVSpeechSynthesisVoice]?
    static func frenchVoices(refresh: Bool = false) -> [AVSpeechSynthesisVoice] {
        if let c = cache, !refresh { return c }
        let list = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("fr") }
            .sorted { score($0) > score($1) }
        cache = list
        return list
    }

    static func score(_ v: AVSpeechSynthesisVoice) -> Int {
        var s = 0
        if v.name.localizedCaseInsensitiveContains("Thomas") { s += 100 }
        switch v.quality {
        case .premium: s += 60
        case .enhanced: s += 30
        default: break
        }
        if v.language == "fr-CH" { s += 5 }
        if v.voiceTraits.contains(.isNoveltyVoice) { s -= 200 }
        return s
    }

    static func qualityLabel(_ v: AVSpeechSynthesisVoice) -> String {
        switch v.quality {
        case .premium: return "Premium"
        case .enhanced: return "Améliorée"
        default: return "Standard"
        }
    }

    static var currentVoice: AVSpeechSynthesisVoice? {
        let id = AppSettings.shared.voiceID
        if !id.isEmpty, let v = AVSpeechSynthesisVoice(identifier: id) { return v }
        return frenchVoices().first ?? AVSpeechSynthesisVoice(language: "fr-FR")
    }

    // MARK: parole

    /// Ouvre une file de phrases. `onStart` : 1re phrase entendue. `onDone` : tout est dit.
    func begin(onStart: (() -> Void)? = nil, onDone: (() -> Void)? = nil) {
        stop()
        self.onStart = onStart
        self.onDone = onDone
        ended = false
        recentSpeech = ""
    }

    func enqueue(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let s = AppSettings.shared
        let u = AVSpeechUtterance(string: t)
        u.voice = Self.currentVoice
        u.rate = AVSpeechUtteranceDefaultSpeechRate * Float(s.speechRate)
        u.pitchMultiplier = Float(s.speechPitch)
        u.preUtteranceDelay = 0
        u.postUtteranceDelay = 0.02
        u.prefersAssistiveTechnologySettings = false
        live.insert(ObjectIdentifier(u))
        recentSpeech += " " + t
        synth.speak(u)
    }

    /// Plus rien n'arrivera dans la file.
    func end() {
        ended = true
        checkDone()
    }

    /// Phrase unique (tests de voix).
    func speak(_ text: String) {
        begin()
        enqueue(text)
        end()
    }

    func stop() {
        onDone = nil
        onStart = nil
        live.removeAll()
        ended = true
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
    }

    var isSpeaking: Bool { synth.isSpeaking }

    private func checkDone() {
        guard ended, live.isEmpty, let done = onDone else { return }
        onDone = nil
        DispatchQueue.main.async { done() }
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        if let start = onStart {
            onStart = nil
            DispatchQueue.main.async { start() }
        }
    }

    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        DispatchQueue.main.async {
            guard self.live.remove(id) != nil else { return }
            self.checkDone()
        }
    }
}

import AVFoundation
import Speech

/// Micro direct : reconnaissance vocale Apple, sur l'appareil si possible (plus rapide).
/// Détecte la fin de ta phrase après un court silence (réglable).
final class SpeechListener: NSObject, ObservableObject {
    @Published var level: CGFloat = 0      // volume du micro (0...1) pour animer les anneaux
    @Published var partial: String = ""

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "fr-CH"))
        ?? SFSpeechRecognizer(locale: Locale(identifier: "fr-FR"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silenceTimer: Timer?
    private var onFinal: ((String) -> Void)?
    private var onPartial: ((String) -> Void)?
    private var silence: TimeInterval = 0.8
    private(set) var isRunning = false
    private var voiceProcessingSet = false

    static func requestPermissions() async -> Bool {
        let speech = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0 == .authorized) }
        }
        let mic = await AVAudioApplication.requestRecordPermission()
        return speech && mic
    }

    static func configureAudioSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playAndRecord, mode: .default,
                           options: [.defaultToSpeaker, .allowBluetoothHFP, .allowBluetoothA2DP, .duckOthers])
        try? s.setPreferredIOBufferDuration(0.01)
        try? s.setActive(true, options: .notifyOthersOnDeactivation)
    }

    /// - silence : secondes sans nouveau mot avant de considérer la phrase finie.
    /// - waitFirst : secondes d'attente si rien n'est dit.
    func start(silence: TimeInterval, waitFirst: TimeInterval = 8,
               onPartial: ((String) -> Void)? = nil,
               onFinal: @escaping (String) -> Void) throws {
        stop()
        guard let recognizer, recognizer.isAvailable else {
            throw AltoToolError(message: "La reconnaissance vocale n'est pas disponible.")
        }
        Self.configureAudioSession()
        self.silence = silence
        self.onFinal = onFinal
        self.onPartial = onPartial
        partial = ""

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.addsPunctuation = true
        req.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        request = req

        let input = engine.inputNode
        // Annulation d'écho : réduit le risque qu'Alto s'entende lui-même.
        if !voiceProcessingSet {
            voiceProcessingSet = true
            try? input.setVoiceProcessingEnabled(true)
            input.voiceProcessingOtherAudioDuckingConfiguration =
                AVAudioVoiceProcessingOtherAudioDuckingConfiguration(enableAdvancedDucking: false, duckingLevel: .min)
        }
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            req.append(buffer)
            guard let ch = buffer.floatChannelData?[0] else { return }
            let n = Int(buffer.frameLength)
            var sum: Float = 0
            for i in 0..<n { sum += ch[i] * ch[i] }
            let rms = sqrt(sum / Float(max(n, 1)))
            let lvl = CGFloat(min(1, rms * 12))
            DispatchQueue.main.async { self?.level = lvl }
        }
        engine.prepare()
        try engine.start()
        isRunning = true
        armSilence(seconds: waitFirst)

        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self, self.isRunning else { return }
                if let result {
                    let text = result.bestTranscription.formattedString
                    if text != self.partial {
                        self.partial = text
                        self.onPartial?(text)
                        self.armSilence(seconds: self.silence)
                    }
                    if result.isFinal { self.finish() }
                } else if error != nil {
                    self.finish()
                }
            }
        }
    }

    /// Relance l'attente (par ex. quand Alto finit de parler et que tu peux répondre).
    func rearm(waitFirst: TimeInterval) {
        guard isRunning else { return }
        partial = ""
        armSilence(seconds: waitFirst)
    }

    private func armSilence(seconds: TimeInterval) {
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            self?.finish()
        }
    }

    private func finish() {
        guard isRunning else { return }
        let text = partial.trimmingCharacters(in: .whitespacesAndNewlines)
        let cb = onFinal
        stop()
        cb?(text)
    }

    func stop() {
        silenceTimer?.invalidate(); silenceTimer = nil
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio(); request = nil
        task?.cancel(); task = nil
        onFinal = nil
        onPartial = nil
        isRunning = false
        level = 0
    }
}

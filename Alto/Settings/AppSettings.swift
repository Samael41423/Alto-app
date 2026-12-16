import SwiftUI

/// Modules de l'app (ordre du menu).
enum AppModule: String, CaseIterable, Identifiable {
    case reseaux, agenda, devoirs, cinema
    var id: String { rawValue }
    var name: String {
        switch self {
        case .reseaux: return "Réseaux"
        case .agenda: return "Agenda"
        case .devoirs: return "Devoirs"
        case .cinema: return "Cinéma"
        }
    }
    var desc: String {
        switch self {
        case .reseaux: return "Instagram et TikTok, de l'idée à la publication"
        case .agenda: return "Ton agenda Google et tes rappels"
        case .devoirs: return "Consigne, plan ou devoir complet"
        case .cinema: return "Séances en Valais et sorties"
        }
    }
    var ready: Bool { false } // les modules arrivent aux étapes 2 à 4
}

/// Modèles Claude proposés dans les réglages (prix en USD par million de jetons).
enum AIModel: String, CaseIterable, Identifiable {
    case haiku = "claude-haiku-5-5"
    case sonnet = "claude-sonnet-5-5"
    case opus = "claude-opus-5-5"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .haiku: return "Haiku"
        case .sonnet: return "Sonnet"
        case .opus: return "Opus"
        }
    }
    var hint: String {
        switch self {
        case .haiku: return "Le plus rapide, quelques centimes par mois"
        case .sonnet: return "Équilibré"
        case .opus: return "Le plus intelligent, le plus cher"
        }
    }
}

enum ReplyLength: String, CaseIterable, Identifiable {
    case courtes, normales, detaillees
    var id: String { rawValue }
    var label: String {
        switch self {
        case .courtes: return "Courtes"
        case .normales: return "Normales"
        case .detaillees: return "Détaillées"
        }
    }
    var instruction: String {
        switch self {
        case .courtes: return "Réponds en une ou deux phrases maximum."
        case .normales: return "Réponds en deux à quatre phrases, sauf si on te demande plus."
        case .detaillees: return "Tu peux développer, jusqu'à huit phrases, toujours à l'oral."
        }
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case auto, clair, sombre
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var scheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .clair: return .light
        case .sombre: return .dark
        }
    }
}

/// Tous les réglages de l'app, enregistrés sur l'iPhone.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let d = UserDefaults.standard

    // Toi
    @Published var firstName: String { didSet { d.set(firstName, forKey: "s.firstName") } }
    @Published var homeCity: String { didSet { d.set(homeCity, forKey: "s.homeCity") } }
    @Published var workCity: String { didSet { d.set(workCity, forKey: "s.workCity") } }
    /// Ce qu'Alto doit savoir sur toi (métier, école…). Reste sur l'iPhone, jamais dans le code.
    @Published var about: String { didSet { d.set(about, forKey: "s.about") } }

    // Alto
    @Published var voiceID: String { didSet { d.set(voiceID, forKey: "alto.voice") } }
    @Published var speechRate: Double { didSet { d.set(speechRate, forKey: "s.speechRate") } }   // 0.8 à 1.3
    @Published var speechPitch: Double { didSet { d.set(speechPitch, forKey: "s.speechPitch") } } // 0.8 à 1.2
    @Published var handsFree: Bool { didSet { d.set(handsFree, forKey: "alto.handsFree") } }
    @Published var replyLength: ReplyLength { didSet { d.set(replyLength.rawValue, forKey: "s.replyLength") } }
    @Published var showSubtitles: Bool { didSet { d.set(showSubtitles, forKey: "s.subtitles") } }
    @Published var haptics: Bool { didSet { d.set(haptics, forKey: "s.haptics") } }

    // Briefing
    @Published var autoBriefing: Bool { didSet { d.set(autoBriefing, forKey: "s.autoBriefing") } }
    @Published var lastBriefingDay: String { didSet { d.set(lastBriefingDay, forKey: "s.lastBriefing") } }

    // IA
    @Published var altoModel: AIModel { didSet { d.set(altoModel.rawValue, forKey: "s.altoModel") } }
    @Published var devoirsModel: AIModel { didSet { d.set(devoirsModel.rawValue, forKey: "s.devoirsModel") } }
    @Published var webSearch: Bool { didSet { d.set(webSearch, forKey: "s.webSearch") } }

    // Dépense
    @Published var budgetUSD: Double { didSet { d.set(budgetUSD, forKey: "s.budget") } }
    @Published var budgetAlert: Bool { didSet { d.set(budgetAlert, forKey: "s.budgetAlert") } }
    /// Bloque tout appel à l'IA une fois le plafond du mois atteint (protège ta carte si l'iPhone est volé).
    @Published var budgetHardStop: Bool { didSet { d.set(budgetHardStop, forKey: "s.budgetHardStop") } }
    /// « Dis Siri, demande à Alto » quand l'iPhone est verrouillé (questions générales seulement).
    @Published var lockedSiri: Bool { didSet { d.set(lockedSiri, forKey: "s.lockedSiri") } }

    // Menu et apparence
    @Published var hiddenModules: Set<String> { didSet { d.set(Array(hiddenModules), forKey: "s.hiddenModules") } }
    @Published var appearance: Appearance { didSet { d.set(appearance.rawValue, forKey: "s.appearance") } }

    private init() {
        firstName = d.string(forKey: "s.firstName") ?? ""
        homeCity = d.string(forKey: "s.homeCity") ?? ""
        workCity = d.string(forKey: "s.workCity") ?? ""
        about = d.string(forKey: "s.about") ?? ""
        voiceID = d.string(forKey: "alto.voice") ?? ""
        speechRate = d.object(forKey: "s.speechRate") as? Double ?? 1.0
        speechPitch = d.object(forKey: "s.speechPitch") as? Double ?? 1.0
        handsFree = d.object(forKey: "alto.handsFree") as? Bool ?? true
        replyLength = ReplyLength(rawValue: d.string(forKey: "s.replyLength") ?? "") ?? .normales
        showSubtitles = d.object(forKey: "s.subtitles") as? Bool ?? true
        haptics = d.object(forKey: "s.haptics") as? Bool ?? true
        autoBriefing = d.object(forKey: "s.autoBriefing") as? Bool ?? true
        lastBriefingDay = d.string(forKey: "s.lastBriefing") ?? ""
        altoModel = AIModel(rawValue: d.string(forKey: "s.altoModel") ?? "") ?? .haiku
        devoirsModel = AIModel(rawValue: d.string(forKey: "s.devoirsModel") ?? "") ?? .opus
        webSearch = d.object(forKey: "s.webSearch") as? Bool ?? true
        budgetUSD = d.object(forKey: "s.budget") as? Double ?? 5
        budgetAlert = d.object(forKey: "s.budgetAlert") as? Bool ?? true
        budgetHardStop = d.object(forKey: "s.budgetHardStop") as? Bool ?? true
        lockedSiri = d.object(forKey: "s.lockedSiri") as? Bool ?? true
        hiddenModules = Set(d.stringArray(forKey: "s.hiddenModules") ?? [])
        appearance = Appearance(rawValue: d.string(forKey: "s.appearance") ?? "") ?? .auto
    }

    var visibleModules: [AppModule] { AppModule.allCases.filter { !hiddenModules.contains($0.rawValue) } }

    func setModule(_ m: AppModule, visible: Bool) {
        if visible { hiddenModules.remove(m.rawValue) } else { hiddenModules.insert(m.rawValue) }
    }
}

/// Temps de silence avant qu'Alto considère que tu as fini de parler.
enum Reactivity: String, CaseIterable, Identifiable {
    case rapide, normale, patiente
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var silence: TimeInterval {
        switch self {
        case .rapide: return 0.65
        case .normale: return 0.9
        case .patiente: return 1.4
        }
    }
}

extension AppSettings {
    var reactivity: Reactivity {
        get { Reactivity(rawValue: UserDefaults.standard.string(forKey: "s.reactivity") ?? "") ?? .rapide }
        set { objectWillChange.send(); UserDefaults.standard.set(newValue.rawValue, forKey: "s.reactivity") }
    }
    /// Alto se réveille quand on dit « Alto » (app ouverte).
    var wakeWord: Bool {
        get { UserDefaults.standard.object(forKey: "s.wakeWord") as? Bool ?? true }
        set { objectWillChange.send(); UserDefaults.standard.set(newValue, forKey: "s.wakeWord") }
    }
    /// Expérimental : continuer d'écouter « Alto » quand l'app est en arrière-plan.
    var backgroundWake: Bool {
        get { UserDefaults.standard.object(forKey: "s.backgroundWake") as? Bool ?? false }
        set { objectWillChange.send(); UserDefaults.standard.set(newValue, forKey: "s.backgroundWake") }
    }
    /// Couper Alto en parlant par-dessus.
    var bargeIn: Bool {
        get { UserDefaults.standard.object(forKey: "s.bargeIn") as? Bool ?? true }
        set { objectWillChange.send(); UserDefaults.standard.set(newValue, forKey: "s.bargeIn") }
    }
}

extension AppSettings {
    var nameOrYou: String { firstName.trimmingCharacters(in: .whitespaces).isEmpty ? "toi" : firstName }
}

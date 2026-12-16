import SwiftUI
import AVFoundation

/// Réglages : tout ce qu'on peut personnaliser, dans le style suisse.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var s = AppSettings.shared
    @ObservedObject private var usage = UsageMeter.shared
    @State private var voices: [AVSpeechSynthesisVoice] = []
    @State private var key = ""   // la clé enregistrée n'est jamais réaffichée ni rechargée à l'écran
    @State private var keySaved = Keychain.has(Keychain.apiKeyName)
    @State private var confirmDeleteKey = false
    @State private var keyTest: String?
    @State private var testing = false
    @State private var confirmReset = false
    @State private var appeared = false
    private let tester = VoiceOut()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 44) {
                header
                sections
                footer
            }
            .padding(Theme.gutter)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.paper.ignoresSafeArea())
        .onAppear {
            voices = VoiceOut.frenchVoices(refresh: true)
            appeared = true
        }
        .preferredColorScheme(s.appearance.scheme)
    }

    // MARK: en-tête

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Alto / Réglages").font(Theme.font(13, .medium))
                Spacer()
                Button("Fermer") { dismiss() }.font(Theme.font(14, .bold))
            }
            .foregroundStyle(Theme.ink)
            Text("Réglages").font(Theme.font(64, .bold)).tracking(-3)
                .lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(Theme.ink)
                .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 24)
                .animation(Theme.ez, value: appeared)
        }
    }

    @ViewBuilder private var sections: some View {
        let list: [AnyView] = [
            AnyView(depense), AnyView(alto), AnyView(briefing), AnyView(intelligence),
            AnyView(toi), AnyView(menu), AnyView(apparence), AnyView(cle), AnyView(raccourcis),
        ]
        ForEach(list.indices, id: \.self) { i in
            list[i]
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 30)
                .animation(Theme.ez.delay(0.05 * Double(i)), value: appeared)
        }
    }

    // MARK: 01 Dépense

    private var depense: some View {
        let month = usage.current
        let total = month.total
        let ratio = s.budgetUSD > 0 ? min(1, total / s.budgetUSD) : 0
        let lines = UsageMeter.Category.allCases
            .compactMap { c in month.lines[c.rawValue].map { (c, $0) } }
            .filter { $0.1.count > 0 }
            .sorted { $0.1.cost > $1.1.cost }
        let maxCost = lines.map(\.1.cost).max() ?? 1

        return NumberedSection(number: 1, title: "Dépense du mois") {
            VStack(alignment: .leading, spacing: 18) {
                Text(Self.monthName()).font(Theme.font(13)).foregroundStyle(Theme.g4).padding(.top, 14)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Self.money(total))
                        .font(Theme.font(72, .bold)).tracking(-3).monospacedDigit()
                        .contentTransition(.numericText())
                    Text("USD").font(Theme.font(17, .bold))
                }
                .foregroundStyle(Theme.ink)

                // Jauge jusqu'au plafond
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(Theme.g2).frame(height: 2)
                            Rectangle().fill(Theme.ink).frame(width: geo.size.width * ratio, height: 6)
                                .animation(Theme.ez, value: ratio)
                        }
                    }
                    .frame(height: 6)
                    HStack {
                        Text("\(month.requests) demandes").font(Theme.font(12))
                        Spacer()
                        Text("Plafond \(Int(s.budgetUSD)) USD").font(Theme.font(12, .medium))
                    }
                    .foregroundStyle(Theme.g4)
                }

                if lines.isEmpty {
                    Text("Aucune dépense ce mois-ci.").font(Theme.font(15)).foregroundStyle(Theme.g4)
                } else {
                    VStack(spacing: 0) {
                        ForEach(lines, id: \.0) { c, line in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(c.label).font(Theme.font(15, .medium))
                                    Text("\(line.count)×").font(Theme.font(12)).foregroundStyle(Theme.g4)
                                    Spacer()
                                    Text(Self.money(line.cost)).font(Theme.font(15, .bold)).monospacedDigit()
                                }
                                Rectangle().fill(Theme.ink)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .frame(height: 3)
                                    .scaleEffect(x: max(0.02, line.cost / maxCost), y: 1, anchor: .leading)
                            }
                            .foregroundStyle(Theme.ink)
                            .padding(.vertical, 12)
                            .overlay(alignment: .bottom) { Rectangle().fill(Theme.hair).frame(height: 1) }
                        }
                    }
                }

                if let prev = usage.previous, prev.total > 0 {
                    Text("Mois passé : \(Self.money(prev.total)) USD").font(Theme.font(13)).foregroundStyle(Theme.g4)
                }

                SettingRow(title: "Plafond mensuel", hint: "Alto te prévient quand tu le dépasses.") {
                    HStack(spacing: 0) {
                        stepButton("−") { s.budgetUSD = max(1, s.budgetUSD - 1) }
                        Text("\(Int(s.budgetUSD)) USD")
                            .font(Theme.font(22, .bold)).monospacedDigit()
                            .contentTransition(.numericText())
                            .frame(maxWidth: .infinity)
                            .animation(Theme.ez, value: s.budgetUSD)
                        stepButton("+") { s.budgetUSD = min(200, s.budgetUSD + 1) }
                    }
                    .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
                }
                ToggleRow(title: "M'avertir au plafond", isOn: $s.budgetAlert)
                ToggleRow(title: "Bloquer au plafond", hint: "Plus aucun appel à l'IA une fois le plafond atteint. Protège ta carte si quelqu'un utilise ton iPhone.", isOn: $s.budgetHardStop)

                Text("Estimation calculée sur l'iPhone à partir de l'usage renvoyé par Claude à chaque réponse. Le montant exact est sur console.anthropic.com.")
                    .font(Theme.font(12)).foregroundStyle(Theme.g4)
                Button("Remettre le compteur à zéro") { confirmReset = true }
                    .buttonStyle(SwissButtonStyle(ghost: true))
                    .confirmationDialog("Remettre la dépense de ce mois à zéro ?", isPresented: $confirmReset) {
                        Button("Remettre à zéro", role: .destructive) { usage.resetCurrentMonth() }
                    }
            }
        }
    }

    private func stepButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(Theme.font(24, .medium)).frame(width: 56, height: 48)
                .foregroundStyle(Theme.paper).background(Theme.ink)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.increase, trigger: s.budgetUSD)
    }

    // MARK: 02 Alto

    private var alto: some View {
        NumberedSection(number: 2, title: "Alto") {
            SettingRow(title: "Voix", hint: "Pour Thomas Premium : Réglages iPhone > Accessibilité > Contenu énoncé > Voix > Français > Thomas, puis télécharger Premium.") {
                VStack(spacing: 0) {
                    if voices.isEmpty {
                        Text("Aucune voix française trouvée.").font(Theme.font(14)).foregroundStyle(Theme.g4)
                    }
                    ForEach(voices, id: \.identifier) { v in
                        let selected = v.identifier == (VoiceOut.currentVoice?.identifier ?? "")
                        Button {
                            s.voiceID = v.identifier
                            tester.speak(s.firstName.isEmpty ? "Salut, c'est Alto. On y va ?" : "Salut \(s.firstName), c'est Alto. On y va ?")
                        } label: {
                            HStack(alignment: .firstTextBaseline) {
                                Text(v.name).font(Theme.font(18, selected ? .bold : .regular))
                                Text(VoiceOut.qualityLabel(v)).font(Theme.font(11, .medium)).tracking(0.8)
                                    .foregroundStyle(Theme.g4)
                                Spacer()
                                Text(v.language).font(Theme.font(11)).foregroundStyle(Theme.g4)
                                Rectangle().fill(selected ? Theme.ink : .clear)
                                    .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
                                    .frame(width: 10, height: 10)
                            }
                            .foregroundStyle(Theme.ink)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            SettingRow(title: "Vitesse de parole") {
                SwissSlider(value: $s.speechRate, range: 0.8...1.3, step: 0.05) { String(format: "%.2f×", $0) }
            }
            SettingRow(title: "Hauteur de voix") {
                SwissSlider(value: $s.speechPitch, range: 0.8...1.2, step: 0.05) { String(format: "%.2f", $0) }
            }
            Button("Écouter la voix") {
                tester.speak("Il est \(Date.now.formatted(date: .omitted, time: .shortened)). Je suis prêt quand tu veux.")
            }
            .buttonStyle(SwissButtonStyle(ghost: true))
            .padding(.vertical, 12)
            SettingRow(title: "Longueur des réponses") {
                SwissPicker(options: ReplyLength.allCases, selection: $s.replyLength) { $0.label }
            }
            SettingRow(title: "Réactivité", hint: "Temps de silence avant qu'Alto réponde. Rapide = rythme d'une vraie conversation.") {
                SwissPicker(options: Reactivity.allCases, selection: $s.reactivity) { $0.label }
            }
            ToggleRow(title: "Réagir à « Alto »", hint: "App ouverte : dis « Alto » suivi de ta question, sans toucher l'écran. App fermée : « Dis Siri, Alto ». Le micro reste allumé tant que l'app est ouverte (point orange).", isOn: $s.wakeWord)
            ToggleRow(title: "Écoute en arrière-plan (expérimental)", hint: "Alto t'entend même quand tu es dans une autre app ou écran verrouillé. Point orange permanent et batterie qui baisse plus vite. Ne marche pas si tu fermes l'app en la balayant ou après un redémarrage.", isOn: $s.backgroundWake)
            ToggleRow(title: "Mains libres", hint: "Alto réécoute tout seul après avoir répondu.", isOn: $s.handsFree)
            ToggleRow(title: "Couper Alto en parlant", hint: "Parle par-dessus sa réponse pour l'interrompre. Marche mieux avec des écouteurs.", isOn: $s.bargeIn)
            ToggleRow(title: "Sous-titres", hint: "Affiche la réponse pendant qu'Alto parle.", isOn: $s.showSubtitles)
            ToggleRow(title: "Vibrations", isOn: $s.haptics)
        }
    }

    // MARK: 03 Briefing

    private var briefing: some View {
        NumberedSection(number: 3, title: "Briefing du matin") {
            ToggleRow(title: "Briefing automatique",
                      hint: "À la première ouverture d'Alto entre 4 h et 12 h : météo, trafic entre chez toi et ton travail, sorties du soir. Tu peux aussi dire « mon briefing ».",
                      isOn: $s.autoBriefing)
        }
    }

    // MARK: 04 Intelligence

    private var intelligence: some View {
        NumberedSection(number: 4, title: "Intelligence") {
            SettingRow(title: "Modèle d'Alto", hint: s.altoModel.hint) {
                SwissPicker(options: AIModel.allCases, selection: $s.altoModel) { $0.label }
            }
            SettingRow(title: "Modèle des devoirs", hint: s.devoirsModel.hint) {
                SwissPicker(options: AIModel.allCases, selection: $s.devoirsModel) { $0.label }
            }
            ToggleRow(title: "Recherche web", hint: "Météo, trafic, cinéma, actu. Environ 1 centime par recherche.", isOn: $s.webSearch)
        }
    }

    // MARK: 05 Toi

    private var toi: some View {
        NumberedSection(number: 5, title: "Toi") {
            SettingRow(title: "Prénom") { SwissField(placeholder: "Prénom", text: $s.firstName) }
            SettingRow(title: "Tu habites à") { SwissField(placeholder: "Ville", text: $s.homeCity) }
            SettingRow(title: "Tu vas à", hint: "École, travail : sert au trafic et aux sorties.") {
                SwissField(placeholder: "Ville", text: $s.workCity)
            }
            SettingRow(title: "À propos de toi") {
                SwissField(placeholder: "Métier, école, ce qu'Alto doit savoir", text: $s.about)
            }
        }
    }

    // MARK: 06 Menu

    private var menu: some View {
        NumberedSection(number: 6, title: "Modules du menu") {
            ForEach(AppModule.allCases) { m in
                ToggleRow(title: m.name, hint: m.ready ? nil : "Arrive bientôt",
                          isOn: Binding(get: { !s.hiddenModules.contains(m.rawValue) },
                                        set: { s.setModule(m, visible: $0) }))
            }
        }
    }

    // MARK: 07 Apparence

    private var apparence: some View {
        NumberedSection(number: 7, title: "Apparence") {
            SettingRow(title: "Mode", hint: "Auto suit le réglage de l'iPhone.") {
                SwissPicker(options: Appearance.allCases, selection: $s.appearance) { $0.label }
            }
        }
    }

    // MARK: 08 Clé API

    private var cle: some View {
        NumberedSection(number: 8, title: "Clé API Claude") {
            SettingRow(title: keySaved ? "Clé enregistrée" : "Aucune clé",
                       hint: "Rangée dans le trousseau chiffré de cet iPhone : jamais sauvegardée, jamais synchronisée, jamais réaffichée. Elle n'est envoyée qu'à Anthropic, en HTTPS.") {
                VStack(alignment: .leading, spacing: 12) {
                    SecureField(keySaved ? "Coller une nouvelle clé pour remplacer" : "sk-ant-…", text: $key)
                        .font(Theme.font(16))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.password)
                        .privacySensitive()
                        .padding(.vertical, 6)
                        .overlay(alignment: .bottom) { Rectangle().fill(Theme.ink).frame(height: 1) }
                    HStack(spacing: 10) {
                        Button("Enregistrer") {
                            let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
                            key = ""  // on vide le champ tout de suite
                            guard k.hasPrefix("sk-ant-"), k.count > 30, !k.contains(" ") else {
                                withAnimation(Theme.ez) { keyTest = "Ça ne ressemble pas à une clé Claude (sk-ant-…)." }
                                return
                            }
                            let ok = Keychain.set(k, for: Keychain.apiKeyName)
                            keySaved = Keychain.has(Keychain.apiKeyName)
                            withAnimation(Theme.ez) { keyTest = ok ? "Clé enregistrée dans le trousseau." : "Impossible d'enregistrer la clé." }
                        }
                        .buttonStyle(SwissButtonStyle())
                        .disabled(key.isEmpty)
                        Button(testing ? "Test…" : "Tester") { Task { await testKey() } }
                            .buttonStyle(SwissButtonStyle(ghost: true))
                            .disabled(testing)
                    }
                    if keySaved {
                        Button("Supprimer la clé de cet iPhone") { confirmDeleteKey = true }
                            .font(Theme.font(13, .medium)).foregroundStyle(Theme.g3)
                            .confirmationDialog("Supprimer la clé API ?", isPresented: $confirmDeleteKey,
                                                titleVisibility: .visible) {
                                Button("Supprimer", role: .destructive) {
                                    Keychain.delete(Keychain.apiKeyName)
                                    keySaved = false
                                    keyTest = "Clé supprimée."
                                }
                            }
                    }
                    if let keyTest {
                        Text(keyTest).font(Theme.font(13, .medium)).foregroundStyle(Theme.ink)
                            .transition(.opacity)
                    }
                }
            }
        }
    }

    private func testKey() async {
        testing = true
        defer { testing = false }
        let t0 = Date()
        do {
            let r = try await ClaudeClient().send(model: AIModel.haiku.rawValue, system: "Réponds seulement : OK.",
                                                   messages: [["role": "user", "content": "Test"]],
                                                   effort: "low", maxTokens: 64)
            if let u = r["usage"] as? [String: Any] {
                UsageMeter.shared.record(model: AIModel.haiku.rawValue, usage: u, category: .tests)
            }
            let dt = Date().timeIntervalSince(t0)
            withAnimation(Theme.ez) { keyTest = String(format: "Clé valide. Réponse en %.1f s.", dt) }
        } catch {
            withAnimation(Theme.ez) { keyTest = error.localizedDescription }
        }
    }

    // MARK: 09 Raccourcis

    private var raccourcis: some View {
        NumberedSection(number: 9, title: "Raccourcis") {
            VStack(alignment: .leading, spacing: 10) {
                Text("« Dis Siri, Alto » ouvre Alto en écoute.")
                Text("Bouton Action : Réglages iPhone > Bouton Action > Raccourci > Parler à Alto.")
                Text("Téléphone dans la poche, avec écouteurs : « Dis Siri, demande à Alto », puis ta question. Marche même verrouillé (réponse lue par Siri).")
                Text("Toucher le dos : Réglages > Accessibilité > Toucher > Toucher le dos > Parler à Alto.")
            }
            .font(Theme.font(15)).foregroundStyle(Theme.ink)
            .padding(.vertical, 16)
            ToggleRow(title: "Siri avec l'iPhone verrouillé",
                      hint: "Verrouillé, Alto ne répond qu'aux questions générales : rien de personnel (agenda, mails…) tant que l'iPhone n'est pas déverrouillé.",
                      isOn: $s.lockedSiri)
        }
    }

    private var footer: some View {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return Text("Alto \(v) (\(b))").font(Theme.font(11)).foregroundStyle(Theme.g4)
    }

    // MARK: formats

    static func money(_ x: Double) -> String {
        x < 0.1 && x > 0 ? String(format: "%.3f", x) : String(format: "%.2f", x)
    }

    static func monthName() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_CH")
        f.dateFormat = "LLLL yyyy"
        return f.string(from: .now).capitalized
    }
}

import SwiftUI

/// Menu principal, identique à la version web : barre du haut, filet qui se dessine,
/// affiche (anneaux en haut à droite, heure géante, salutation), index numéroté,
/// carte « Aujourd'hui côté réseaux », pied de page.
struct RootView: View {
    @EnvironmentObject var alto: AltoSession
    @ObservedObject private var settings = AppSettings.shared
    @State private var showSettings = false
    @State private var appeared = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    topBar
                    rule
                    hero
                    index
                    todayCard
                    footer
                }
                .padding(.bottom, 120)
            }
            .background(Theme.paper.ignoresSafeArea())

            AltoFab { alto.open(listening: true) }
                .padding(Theme.gutter)
                .opacity(appeared ? 1 : 0)
                .animation(Theme.ez.delay(0.8), value: appeared)

            if alto.isOpen {
                AltoView()
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .animation(Theme.io, value: alto.isOpen)
        .fullScreenCover(isPresented: $showSettings) { SettingsView() }
        .preferredColorScheme(settings.appearance.scheme)
        .onAppear {
            appeared = true
            switch DemoMode.screen {
            case "reglages": DemoMode.fillUsage(); showSettings = true
            case "alto", "ecoute": alto.demo(listening: DemoMode.screen == "ecoute")
            default: break
            }
        }
    }

    // MARK: barre du haut + filet

    private var topBar: some View {
        HStack {
            Text(settings.firstName.isEmpty ? "Alto" : settings.firstName)
            Spacer()
            Text(Self.dayFormatter.string(from: .now).capitalizedFirst)
            Button { showSettings = true } label: {
                Image(systemName: "slider.horizontal.3").font(.system(size: 14, weight: .medium))
            }
            .padding(.leading, 14)
            .accessibilityLabel("Réglages")
        }
        .font(Theme.font(13, .medium))
        .foregroundStyle(Theme.ink)
        .frame(minHeight: 52)
        .padding(.horizontal, Theme.gutter)
    }

    private var rule: some View {
        Rectangle().fill(Theme.ink).frame(height: 1)
            .scaleEffect(x: appeared ? 1 : 0, y: 1, anchor: .leading)
            .animation(Theme.ez.speed(0.6), value: appeared)
            .padding(.horizontal, Theme.gutter)
    }

    // MARK: affiche

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: .now)
        return h < 5 || h >= 18 ? "Bonsoir" : h < 12 ? "Bonjour" : "Salut"
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            RingsPoster()
            VStack(alignment: .leading, spacing: 0) {
                TimelineView(.periodic(from: .now, by: 5)) { ctx in
                    Text(Self.hhmm.string(from: ctx.date))
                        .font(Theme.font(150, .bold))
                        .tracking(-10)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.leading, -5)
                        .rise(appeared, delay: 0.35)
                }
                Text(settings.firstName.isEmpty ? "\(greeting)." : "\(greeting), \(settings.firstName).")
                    .font(Theme.font(42, .bold)).tracking(-1.9)
                    .padding(.top, 16)
                    .rise(appeared, delay: 0.5)
                Text("Toutes tes apps au même endroit.")
                    .font(Theme.font(15)).foregroundStyle(Theme.g4)
                    .padding(.top, 12)
                    .rise(appeared, delay: 0.62)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .frame(height: min(max(UIScreen.main.bounds.height * 0.64, 400), 600))
        .clipped()
    }

    // MARK: index

    private var index: some View {
        let mods = settings.visibleModules
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Index").font(Theme.font(14, .bold))
                Spacer()
                Text("\(mods.filter(\.ready).count) modules actifs").font(Theme.font(14)).foregroundStyle(Theme.g4)
            }
            .foregroundStyle(Theme.ink)
            .padding(.top, 10).padding(.bottom, 12)
            .overlay(alignment: .top) { Rectangle().fill(Theme.ink).frame(height: 2) }
            .rise(appeared, delay: 0.6)

            ForEach(Array(mods.enumerated()), id: \.element.id) { i, m in
                ModuleRow(index: i + 1, module: m)
                    .rise(appeared, delay: 0.6 + 0.055 * Double(i + 1))
            }
            Rectangle().fill(Theme.ink).frame(height: 1)
        }
        .padding(.top, 34)
        .padding(.horizontal, Theme.gutter)
    }

    // MARK: aujourd'hui

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Aujourd'hui côté réseaux").font(Theme.font(14, .bold))
                .padding(.top, 10).padding(.bottom, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(Theme.ink).frame(height: 2) }
            HStack(alignment: .top, spacing: 18) {
                figure(0, "post prévu", "posts prévus")
                figure(0, "idée en stock", "idées en stock")
            }
            .padding(.vertical, 6)
            Button {} label: {
                HStack {
                    Text("Ouvrir les Réseaux")
                    Spacer()
                    Text("bientôt").font(Theme.font(13)).opacity(0.6)
                }
                .font(Theme.font(17, .bold)).tracking(-0.3)
                .padding(.horizontal, 20)
                .frame(minHeight: 60)
                .foregroundStyle(Theme.paper)
                .background(Theme.ink)
            }
            .buttonStyle(PressScale())
            .padding(.top, 16)
            .disabled(true)
        }
        .foregroundStyle(Theme.ink)
        .padding(.top, 56)
        .padding(.horizontal, Theme.gutter)
        .rise(appeared, delay: 0.9)
    }

    private func figure(_ n: Int, _ one: String, _ many: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(n)").font(Theme.font(120, .bold)).tracking(-8).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5)
                .padding(.leading, -4)
            Text(n > 1 ? many : one)
                .font(Theme.font(14)).foregroundStyle(Theme.g4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footer: some View {
        HStack {
            Text("Alto")
            Spacer()
            Text("Noir, blanc, Helvetica")
        }
        .font(Theme.font(12)).foregroundStyle(Theme.g4)
        .padding(.top, 10)
        .overlay(alignment: .top) { Rectangle().fill(Theme.ink).frame(height: 1) }
        .padding(.top, 56)
        .padding(.horizontal, Theme.gutter)
        .rise(appeared, delay: 1.0)
    }

    // MARK: formats

    /// Heure suisse sur 24 h.
    static let hhmm: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_CH")
        f.timeZone = TimeZone(identifier: "Europe/Zurich")
        f.dateFormat = "HH:mm"
        return f
    }()

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_CH")
        f.dateFormat = "EEEE d MMMM"
        return f
    }()
}

/// Ligne d'index : numéro, grand nom, description ; l'aplat noir monte au toucher.
struct ModuleRow: View {
    let index: Int
    let module: AppModule
    @State private var pressed = false

    var body: some View {
        let soon = !module.ready
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(String(format: "%02d", index))
                .font(Theme.font(13, .medium)).monospacedDigit()
                .foregroundStyle(pressed ? Theme.g3 : Theme.g4)
                .frame(width: 40, alignment: .leading)
            VStack(alignment: .leading, spacing: 7) {
                Text(module.name)
                    .font(Theme.font(42, soon ? .regular : .bold)).tracking(-2.1)
                    .foregroundStyle(soon ? Theme.g3 : (pressed ? Theme.paper : Theme.ink))
                Text(soon ? "Prochainement" : module.desc)
                    .font(Theme.font(14))
                    .foregroundStyle(soon ? Theme.g3 : (pressed ? Theme.g3 : Theme.g4))
            }
            .offset(x: pressed ? 10 : 0)
            Spacer()
            if !soon {
                Text("→").font(Theme.font(24, .light))
                    .foregroundStyle(pressed ? Theme.paper : Theme.ink)
                    .offset(x: pressed ? -4 : 0)
            }
        }
        .padding(.top, 17).padding(.bottom, 19)
        .background(alignment: .bottom) {
            Rectangle().fill(Theme.ink)
                .padding(.horizontal, -Theme.gutter)
                .scaleEffect(x: 1, y: pressed ? 1 : 0, anchor: .bottom)
        }
        .overlay(alignment: .top) { Rectangle().fill(Theme.hair).frame(height: 1) }
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0, maximumDistance: 30, perform: {}, onPressingChanged: { p in
            guard !soon else { return }
            withAnimation(Theme.ez) { pressed = p }
        })
        .animation(Theme.ez, value: pressed)
    }
}

/// Bouton noir « Alto » fixe en bas à droite.
struct AltoFab: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Circle().fill(Theme.paper).frame(width: 10, height: 10)
                Text("Alto").font(Theme.font(16, .bold))
            }
            .foregroundStyle(Theme.paper)
            .padding(.horizontal, 20).padding(.vertical, 16)
            .background(Theme.ink)
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("Parler à Alto")
    }
}

struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Theme.ez, value: configuration.isPressed)
    }
}

extension View {
    /// Entrée « xRise » du web : monte et apparaît, avec un délai.
    func rise(_ on: Bool, delay: Double) -> some View {
        self.opacity(on ? 1 : 0)
            .offset(y: on ? 0 : 28)
            .animation(Theme.ez.speed(0.65).delay(delay), value: on)
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

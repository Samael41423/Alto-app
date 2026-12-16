import SwiftUI

/// Écran d'Alto : fond de l'app assombri et flouté, « ALTO » en haut, anneaux animés au centre
/// (toucher = parler), sous-titre discret. Toucher le fond ferme.
struct AltoView: View {
    @EnvironmentObject var alto: AltoSession
    @ObservedObject private var settings = AppSettings.shared
    @State private var writing = false
    @State private var draft = ""

    var body: some View {
        ZStack {
            // Flou de l'app derrière (remplacé par un aplat dans les captures du simulateur, sans GPU).
            if DemoMode.isOn {
                Color(white: 0.16).ignoresSafeArea()
            } else {
                Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            }
            Color.black.opacity(0.45).ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { alto.close() }

            VStack(spacing: 0) {
                Text("ALTO")
                    .font(Theme.font(13, .bold)).tracking(6)
                    .foregroundStyle(.white)
                    .padding(.top, 24)
                Text(statusText)
                    .font(Theme.font(11)).tracking(1.5)
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.top, 6)

                Spacer()
                AltoLive(listener: alto.listener)

                controls.padding(.bottom, 20)
            }
        }
    }

    private var statusText: String {
        switch alto.phase {
        case .idle: return "TOUCHE LE CERCLE POUR PARLER"
        case .listening: return "JE T'ÉCOUTE"
        case .thinking: return "JE RÉFLÉCHIS"
        case .speaking: return "TOUCHE POUR M'INTERROMPRE"
        }
    }

    @ViewBuilder private var controls: some View {
        if writing {
            HStack {
                TextField("Écris à Alto", text: $draft)
                    .font(Theme.font(16)).foregroundStyle(.white)
                    .submitLabel(.send)
                    .onSubmit { alto.typed(draft); draft = ""; writing = false }
                Button("Envoyer") { alto.typed(draft); draft = ""; writing = false }
                    .font(Theme.font(14, .medium)).foregroundStyle(.white)
            }
            .padding(14)
            .overlay(Rectangle().stroke(.white.opacity(0.5), lineWidth: 1))
            .padding(.horizontal, 20)
        } else {
            HStack(spacing: 28) {
                Button("Écrire") { writing = true }
                Button(settings.handsFree ? "Mains libres : oui" : "Mains libres : non") { settings.handsFree.toggle() }
                Button("Fermer") { alto.close() }
            }
            .font(Theme.font(13, .medium))
            .foregroundStyle(.white.opacity(0.75))
        }
    }
}

/// Partie qui suit le micro en direct (volume et texte entendu).
struct AltoLive: View {
    @EnvironmentObject var alto: AltoSession
    @ObservedObject var listener: SpeechListener

    var body: some View {
        VStack(spacing: 0) {
            AltoRings(phase: alto.phase, level: listener.level)
                .frame(width: 260, height: 260)
                .contentShape(Circle())
                .onTapGesture { alto.tapOrb() }
                .accessibilityLabel("Parler")
            Spacer()
            Text(alto.phase == .listening ? listener.partial : alto.subtitle)
                .font(Theme.font(17))
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.center)
                .lineLimit(5)
                .padding(.horizontal, 32)
                .frame(minHeight: 90)
                .animation(Theme.ez, value: alto.subtitle)
        }
    }
}

/// Anneaux concentriques : tournent lentement, respirent avec la voix.
struct AltoRings: View {
    let phase: AltoSession.Phase
    let level: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: DemoMode.isOn)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            Canvas { g, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r0 = min(size.width, size.height) / 2
                let pulse: CGFloat = {
                    switch phase {
                    case .listening: return 1 + level * 0.18
                    case .thinking: return 1 + 0.03 * CGFloat(sin(t * 4))
                    case .speaking: return 1 + 0.05 * CGFloat(sin(t * 7))
                    case .idle: return 1 + 0.015 * CGFloat(sin(t * 1.5))
                    }
                }()
                let speed: Double = phase == .thinking ? 1.6 : 0.25
                let rings: [(CGFloat, CGFloat, Int, Double)] = [
                    // rayon relatif, épaisseur, segments, sens
                    (0.98, 1.5, 4, 1), (0.84, 1, 0, -1), (0.72, 5, 60, 1),
                    (0.58, 3, 6, -1), (0.44, 2, 40, 1), (0.32, 2.5, 8, -1), (0.2, 1, 0, 1),
                ]
                for (i, ring) in rings.enumerated() {
                    let (rr, w, segs, dir) = ring
                    let r = r0 * rr * (i < 3 ? pulse : 1 + (pulse - 1) * 0.5)
                    let rot = Angle.radians(t * speed * dir * (1 + Double(i) * 0.15))
                    var p = Path()
                    if segs == 0 {
                        p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
                    } else {
                        let step = 2 * Double.pi / Double(segs)
                        let fill = segs > 20 ? 0.35 : 0.75
                        for k in 0..<segs {
                            let a0 = rot.radians + Double(k) * step
                            var seg = Path()
                            seg.addArc(center: c, radius: r, startAngle: .radians(a0),
                                       endAngle: .radians(a0 + step * fill), clockwise: false)
                            p.addPath(seg)
                        }
                    }
                    g.stroke(p, with: .color(.white.opacity(phase == .idle ? 0.75 : 1)), lineWidth: w)
                }
                let core = r0 * 0.1 * pulse
                g.fill(Path(ellipseIn: CGRect(x: c.x - core, y: c.y - core, width: core * 2, height: core * 2)),
                       with: .color(.white))
            }
        }
    }
}

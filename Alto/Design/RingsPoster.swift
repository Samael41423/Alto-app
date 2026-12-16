import SwiftUI

/// Anneaux concentriques du menu (repris de la version web) : centrés sur le coin en haut à droite,
/// certains en pointillés, qui tournent lentement dans des sens opposés.
struct RingsPoster: View {
    /// rayon, épaisseur, pointillés, durée d'un tour (0 = fixe), sens inverse — sur une base de 400 points.
    private static let rings: [(r: CGFloat, w: CGFloat, dash: [CGFloat], s: Double, reverse: Bool)] = [
        (40, 0, [], 0, false), (58, 6, [], 90, true), (82, 22, [2, 6], 140, false), (112, 2, [], 0, false),
        (136, 30, [90, 18], 110, true), (172, 3, [1, 7], 70, false), (196, 12, [], 0, false),
        (222, 2, [40, 10], 160, true), (246, 26, [6, 10], 200, false), (284, 4, [], 0, false),
        (306, 8, [120, 40, 10, 40], 240, true),
    ]

    @State private var shown = false

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, 600)
            let k = side / 400
            let center = CGPoint(x: geo.size.width, y: 0)
            TimelineView(.animation(minimumInterval: 1 / 30, paused: DemoMode.isOn)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(Self.rings.indices, id: \.self) { i in
                        let ring = Self.rings[i]
                        let d = ring.r * 2 * k
                        let angle = ring.s > 0 ? (t / ring.s * 360).truncatingRemainder(dividingBy: 360) * (ring.reverse ? -1 : 1) : 0
                        Group {
                            if ring.w == 0 {
                                Circle().fill(Theme.ink)
                            } else {
                                Circle().stroke(Theme.ink, style: StrokeStyle(lineWidth: ring.w * k, dash: ring.dash.map { $0 * k }))
                            }
                        }
                        .frame(width: d, height: d)
                        .rotationEffect(.degrees(angle))
                        .position(center)
                        // Entrée : chaque anneau grandit et pivote depuis le coin, en cascade.
                        .scaleEffect(shown ? 1 : 0.55, anchor: .topTrailing)
                        .rotationEffect(.degrees(shown ? 0 : -25), anchor: .topTrailing)
                        .opacity(shown ? 1 : 0)
                        .animation(Theme.ez.speed(0.5).delay(0.1 + 0.07 * Double(i)), value: shown)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { shown = true }
    }
}

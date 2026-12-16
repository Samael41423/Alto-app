import SwiftUI

/// Système de design suisse noir et blanc (repris du prototype web).
/// Papier / encre s'inversent en mode sombre. Aucune couleur d'accent.
enum Theme {
    static let paper = Color(light: .white, dark: .black)
    static let ink = Color(light: .black, dark: .white)
    static let g1 = Color(light: Color(white: 0.96), dark: Color(white: 0.08))
    static let g2 = Color(light: Color(white: 0.85), dark: Color(white: 0.22))
    static let g3 = Color(light: Color(white: 0.62), dark: Color(white: 0.45))
    static let g4 = Color(light: Color(white: 0.42), dark: Color(white: 0.62))
    static let hair = Color(light: Color(white: 0.0, opacity: 0.14), dark: Color(white: 1.0, opacity: 0.18))

    static let gutter: CGFloat = 20

    /// Helvetica Neue, déjà présente dans iOS.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "HelveticaNeue-Bold"
        case .medium, .semibold: name = "HelveticaNeue-Medium"
        case .light, .thin, .ultraLight: name = "HelveticaNeue-Light"
        default: name = "HelveticaNeue"
        }
        return .custom(name, size: size)
    }

    /// Sortie exponentielle, l'équivalent de --ez cubic-bezier(.16,1,.3,1).
    static let ez = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.7)
    static let io = Animation.timingCurve(0.65, 0, 0.35, 1, duration: 0.6)
}

extension Color {
    init(light: Color, dark: Color) {
        self = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
    }
}

/// Étiquette de section : texte en capitales sur un filet de 2 px.
struct SectionLabel: View {
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Rectangle().fill(Theme.ink).frame(height: 2)
            Text(text.uppercased())
                .font(Theme.font(11, .medium))
                .tracking(1.2)
                .foregroundStyle(Theme.ink)
        }
    }
}

/// Bouton plein noir, angles droits ; l'aplat monte au toucher.
struct SwissButtonStyle: ButtonStyle {
    var ghost = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.font(15, .medium))
            .padding(.vertical, 14).padding(.horizontal, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(ghost ? (configuration.isPressed ? Theme.paper : Theme.ink) : Theme.paper)
            .background(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    Rectangle().fill(ghost ? Theme.paper : Theme.ink)
                    if ghost {
                        Rectangle().fill(Theme.ink)
                            .scaleEffect(x: 1, y: configuration.isPressed ? 1 : 0, anchor: .bottom)
                    }
                }
            }
            .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
            .animation(Theme.ez, value: configuration.isPressed)
    }
}

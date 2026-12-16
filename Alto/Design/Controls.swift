import SwiftUI

/// Contrôles du système suisse : angles droits, noir et blanc, filets fins.

/// Interrupteur carré : vide = non, plein = oui.
struct SwissToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(alignment: .center, spacing: 12) {
                configuration.label
                Spacer(minLength: 12)
                ZStack {
                    Rectangle().stroke(Theme.ink, lineWidth: 1.5)
                    Rectangle().fill(Theme.ink)
                        .scaleEffect(configuration.isOn ? 1 : 0.001, anchor: .bottom)
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.paper)
                        .opacity(configuration.isOn ? 1 : 0)
                }
                .frame(width: 22, height: 22)
                .animation(Theme.ez, value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: configuration.isOn)
    }
}

/// Choix parmi quelques options : mots soulignés, le trait glisse vers le choix.
struct SwissPicker<T: Hashable & Identifiable>: View {
    let options: [T]
    @Binding var selection: T
    let label: (T) -> String
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 20) {
            ForEach(options) { o in
                let on = o == selection
                Button { withAnimation(Theme.ez) { selection = o } } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(label(o))
                            .font(Theme.font(15, on ? .bold : .regular))
                            .foregroundStyle(on ? Theme.ink : Theme.g4)
                        ZStack {
                            Rectangle().fill(.clear).frame(height: 2)
                            if on { Rectangle().fill(Theme.ink).frame(height: 2).matchedGeometryEffect(id: "u", in: ns) }
                        }
                    }
                    .fixedSize()
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Ligne de réglage : titre, petite explication, contrôle ; filet en dessous.
struct SettingRow<Control: View>: View {
    let title: String
    var hint: String? = nil
    @ViewBuilder var control: () -> Control

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.font(17, .medium)).foregroundStyle(Theme.ink)
                if let hint { Text(hint).font(Theme.font(12)).foregroundStyle(Theme.g4) }
            }
            control()
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hair).frame(height: 1) }
    }
}

/// Interrupteur sur une ligne complète.
struct ToggleRow: View {
    let title: String
    var hint: String? = nil
    @Binding var isOn: Bool
    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.font(17, .medium)).foregroundStyle(Theme.ink)
                if let hint { Text(hint).font(Theme.font(12)).foregroundStyle(Theme.g4).multilineTextAlignment(.leading) }
            }
        }
        .toggleStyle(SwissToggleStyle())
        .padding(.vertical, 16)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.hair).frame(height: 1) }
    }
}

/// Champ texte souligné.
struct SwissField: View {
    let placeholder: String
    @Binding var text: String
    var body: some View {
        TextField(placeholder, text: $text)
            .font(Theme.font(20, .medium))
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.ink).frame(height: 1) }
    }
}

/// En-tête de section numéroté : « 01 » géant + étiquette.
struct NumberedSection<Content: View>: View {
    let number: Int
    let title: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(String(format: "%02d", number))
                    .font(Theme.font(13, .medium)).monospacedDigit()
                Text(title.uppercased())
                    .font(Theme.font(13, .bold)).tracking(1.4)
                Spacer()
            }
            .foregroundStyle(Theme.ink)
            .padding(.top, 10)
            .overlay(alignment: .top) { Rectangle().fill(Theme.ink).frame(height: 2) }
            .padding(.bottom, 4)
            content()
        }
    }
}

/// Curseur fin, noir.
struct SwissSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String
    var body: some View {
        HStack(spacing: 14) {
            Slider(value: $value, in: range, step: step).tint(Theme.ink)
            Text(format(value)).font(Theme.font(15, .medium)).monospacedDigit()
                .frame(width: 56, alignment: .trailing)
        }
    }
}

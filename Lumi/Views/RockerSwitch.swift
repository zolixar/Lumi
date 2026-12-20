import SwiftUI

/// A tactile architectural wall rocker switch. The pressed-in half shows state, with a warm indicator slit when lit.
struct RockerSwitch: View {
    @Binding var isOn: Bool
    var glowColour: Color = .accent

    var body: some View {
        Button { isOn.toggle() } label: {
            ZStack {
                // Outer faceplate with subtle chamfer & depth shadow.
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        LinearGradient(colors: [Color.tape.mix(with: .white, by: 0.08), Color.tape.mix(with: .black, by: 0.08)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(.white.opacity(0.45), lineWidth: 0.75)
                    }
                    .shadow(color: .black.opacity(0.48), radius: 8, y: 4)

                // Recessed switch well.
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(.black.opacity(0.42))
                    .padding(11)

                // Two-half rocker paddle.
                VStack(spacing: 0) {
                    half(pressed: isOn, isTop: true) {
                        VStack(spacing: 5) {
                            Capsule()
                                .fill(isOn ? glowColour : Color(white: 0.35).opacity(0.25))
                                .frame(width: 14, height: 3)
                                .shadow(color: isOn ? glowColour.opacity(0.85) : .clear, radius: 4)
                            Capsule().frame(width: 3, height: 13)
                        }
                    }
                    half(pressed: !isOn, isTop: false) {
                        Circle().strokeBorder(lineWidth: 2.8).frame(width: 14, height: 14)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                .padding(13)
            }
            .frame(width: 86, height: 132)
        }
        .buttonStyle(PressStyle())
        .animation(.snappy(duration: 0.18), value: isOn)
        .sensoryFeedback(.impact(weight: .heavy), trigger: isOn)
        .accessibilityRepresentation { Toggle("Lights", isOn: $isOn) }
    }

    private func half(pressed: Bool, isTop: Bool, @ViewBuilder mark: () -> some View) -> some View {
        let topTone: Double = pressed ? 0.68 : 0.98
        let bottomTone: Double = pressed ? 0.80 : 0.90
        return Rectangle()
            .fill(
                LinearGradient(
                    colors: isTop ? [Color(white: topTone), Color(white: bottomTone)]
                                  : [Color(white: bottomTone), Color(white: topTone)],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .overlay { mark().foregroundStyle(Color(white: pressed ? 0.22 : 0.34)) }
    }
}

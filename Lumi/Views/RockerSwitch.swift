import SwiftUI

/// Machined graphite wall rocker switch with concentric radii (18 -> 11 -> 8),
/// top-lit 1px specular rim, and a luminous status slit when powered on.
struct RockerSwitch: View {
    @Binding var isOn: Bool
    var glowColour: Color = DS.Colors.green

    var body: some View {
        Button { isOn.toggle() } label: {
            ZStack {
                // Machined graphite faceplate with subtle top glaze and hairline rim.
                let outer = RoundedRectangle(cornerRadius: 18, style: .continuous)
                outer
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x35353B), Color(hex: 0x242429)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        outer.strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.26), .white.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                    }
                    .shadow(color: .black.opacity(0.45), radius: 12, y: 6)

                // Recessed switch well.
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(hex: 0x151517))
                    .overlay {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(.white.opacity(0.06), lineWidth: 0.75)
                    }
                    .padding(9)

                // Two-half tactile graphite paddle.
                VStack(spacing: 0) {
                    half(pressed: isOn, isTop: true) {
                        VStack(spacing: 5) {
                            Capsule()
                                .fill(isOn ? glowColour : Color.white.opacity(0.14))
                                .frame(width: 18, height: 3.5)
                                .shadow(color: isOn ? glowColour.opacity(0.9) : .clear, radius: 5)
                            Capsule()
                                .frame(width: 2.8, height: 12)
                        }
                    }
                    Rectangle()
                        .fill(Color.black.opacity(0.32))
                        .frame(height: 1)
                    half(pressed: !isOn, isTop: false) {
                        Circle()
                            .strokeBorder(lineWidth: 2.5)
                            .frame(width: 13, height: 13)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(.white.opacity(0.10), lineWidth: 0.75)
                }
                .padding(11)
            }
            .frame(width: 82, height: 126)
        }
        .buttonStyle(PressStyle())
        .animation(DS.Motion.standard, value: isOn)
        .sensoryFeedback(.impact(weight: .heavy), trigger: isOn)
        .accessibilityRepresentation { Toggle("Lights", isOn: $isOn) }
    }

    private func half(pressed: Bool, isTop: Bool, @ViewBuilder mark: () -> some View) -> some View {
        let topTone: Color = pressed ? Color(hex: 0x26262B) : Color(hex: 0x45454C)
        let bottomTone: Color = pressed ? Color(hex: 0x2F2F35) : Color(hex: 0x37373D)
        return Rectangle()
            .fill(
                LinearGradient(
                    colors: isTop ? [topTone, bottomTone] : [bottomTone, topTone],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay {
                mark()
                    .foregroundStyle(pressed ? Color.white.opacity(0.88) : Color.white.opacity(0.45))
            }
    }
}

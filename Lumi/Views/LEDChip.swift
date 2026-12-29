import SwiftUI

/// One 5050 LED swatch tile: tactile recessed housing with a glossy round emitter lens and emerald selection ring.
struct LEDChip: View {
    var colour: Color
    var isSelected = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let corner = max(6, side * 0.24)
            ZStack {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(scheme == .dark ? DS.Colors.wellDark : DS.Colors.wellLight)
                    .overlay {
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .strokeBorder(DS.Colors.hair, lineWidth: 1)
                    }

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [colour.mix(with: .white, by: 0.25), colour],
                            center: .init(x: 0.38, y: 0.36),
                            startRadius: 0,
                            endRadius: side * 0.45
                        )
                    )
                    .padding(side * 0.14)

                Ellipse()
                    .fill(.white.opacity(0.42))
                    .frame(width: side * 0.22, height: side * 0.12)
                    .offset(x: -side * 0.12, y: -side * 0.14)

                Circle()
                    .strokeBorder(.black.opacity(scheme == .dark ? 0.24 : 0.12), lineWidth: max(0.75, side * 0.025))
                    .padding(side * 0.14)
            }
            .frame(width: side, height: side)
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: corner + 2.5, style: .continuous)
                        .strokeBorder(DS.Colors.green, lineWidth: 2.2)
                        .padding(-3)
                }
            }
            .shadow(
                color: isSelected ? colour.opacity(scheme == .dark ? 0.65 : 0.35) : .clear,
                radius: isSelected ? side * 0.26 : 0
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

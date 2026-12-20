import SwiftUI

/// One 5050 LED package: a square ceramic housing with a round glossy lens and soft aura when selected.
struct LEDChip: View {
    var colour: Color
    var isSelected = false

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: side * 0.16, style: .continuous)
                    .fill(
                        LinearGradient(colors: [Color.tape.mix(with: .white, by: 0.08), Color.tape.mix(with: .black, by: 0.06)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                Circle()
                    .fill(
                        RadialGradient(colors: [colour.mix(with: .white, by: 0.25), colour],
                                       center: .init(x: 0.4, y: 0.38), startRadius: 0, endRadius: side * 0.45)
                    )
                    .padding(side * 0.11)
                // Tiny glass highlight on lens.
                Ellipse()
                    .fill(.white.opacity(0.38))
                    .frame(width: side * 0.22, height: side * 0.13)
                    .offset(x: -side * 0.13, y: -side * 0.15)
                Circle()
                    .strokeBorder(.black.opacity(0.2), lineWidth: max(1, side * 0.03))
                    .padding(side * 0.11)
            }
            .frame(width: side, height: side)
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: side * 0.26, style: .continuous)
                        .strokeBorder(.white, lineWidth: 2.5)
                        .padding(-4.5)
                }
            }
            .shadow(color: isSelected ? colour.opacity(0.85) : .black.opacity(0.25), radius: isSelected ? side * 0.34 : 2, y: isSelected ? 0 : 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

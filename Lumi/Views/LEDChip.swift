import SwiftUI

/// One colour of light, flat and in full colour. The chosen one draws back inside a ring of ink.
struct LEDChip: View {
    var colour: Color
    var isSelected = false
    @Environment(\.self) private var environment

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let ring = max(2, side * 0.075)
            Circle()
                .fill(colour)
                .overlay(Circle().strokeBorder(colour.outline(on: DS.Colors.paper, in: environment)))
                .padding(isSelected ? ring * 2 : 0)
                .overlay { Circle().strokeBorder(DS.Colors.ink, lineWidth: ring).opacity(isSelected ? 1 : 0) }
                .frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .motion(DS.Motion.press, value: isSelected)
    }
}

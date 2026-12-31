import SwiftUI

/// Every colour, in full. Tap one, or drag across to sweep the strip through them.
struct ColourGrid: View {
    var selection: RGB?
    var onSelect: (RGB) -> Void

    @State private var touched: Swatch?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let spacing: CGFloat = 9

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: spacing) {
                ForEach(Swatch.grid, id: \.self) { row in
                    HStack(spacing: spacing) {
                        ForEach(row) { swatch in
                            LEDChip(colour: swatch.rgb.color, isSelected: selection == swatch.rgb)
                                .scaleEffect(touched == swatch && !reduceMotion ? 1.18 : 1)
                                .zIndex(touched == swatch ? 1 : 0)
                                .accessibilityElement()
                                .accessibilityLabel(swatch.name)
                                .accessibilityAddTraits(selection == swatch.rgb ? [.isButton, .isSelected] : .isButton)
                                .accessibilityAction { onSelect(swatch.rgb) }
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { pick(at: $0.location, in: proxy.size) }
                    .onEnded { _ in touched = nil }
            )
            .motion(DS.Motion.press, value: touched)
        }
        .aspectRatio(CGFloat(Swatch.grid[0].count) / CGFloat(Swatch.grid.count), contentMode: .fit)
        .sensoryFeedback(.selection, trigger: touched) { _, new in new != nil }
    }

    private func pick(at point: CGPoint, in size: CGSize) {
        let row = Swatch.grid[clamp(Int(point.y / size.height * CGFloat(Swatch.grid.count)), Swatch.grid.count)]
        let swatch = row[clamp(Int(point.x / size.width * CGFloat(row.count)), row.count)]
        guard swatch != touched else { return }
        touched = swatch
        onSelect(swatch.rgb)
    }

    private func clamp(_ index: Int, _ count: Int) -> Int { min(max(index, 0), count - 1) }
}

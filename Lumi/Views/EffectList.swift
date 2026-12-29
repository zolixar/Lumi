import SwiftUI

/// Built-in controller effects grouped into top-lit Graphite cards by motion style,
/// each effect rendered as a tactile recessed strip carrying its emitter palette.
struct EffectList: View {
    var selection: UInt8?
    var onSelect: (StripEffect) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(StripEffect.Style.allCases, id: \.self) { style in
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        TintedIconTile(systemName: style.symbol, color: style.tint, size: 32, iconSize: 15)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(style.rawValue)
                                .font(DS.Font.cardTitle(16))
                                .foregroundStyle(DS.Colors.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(style.summary)
                                .font(.system(size: 13))
                                .foregroundStyle(DS.Colors.inkMuted)
                        }
                    }

                    FlowLayout(spacing: 9) {
                        ForEach(StripEffect.all.filter { $0.style == style }) { effect in
                            Button { onSelect(effect) } label: { segment(effect) }
                                .buttonStyle(PressStyle())
                                .accessibilityLabel(effect.name)
                                .accessibilityAddTraits(selection == effect.code ? .isSelected : [])
                        }
                    }
                }
                .panel()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func segment(_ effect: StripEffect) -> some View {
        let isSelected = selection == effect.code
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        return HStack(spacing: 5) {
            ForEach(Array(effect.colours.enumerated()), id: \.offset) { _, colour in
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [colour.color.mix(with: .white, by: 0.25), colour.color],
                            center: .init(x: 0.38, y: 0.36),
                            startRadius: 0,
                            endRadius: 10
                        )
                    )
                    .overlay(Circle().strokeBorder(.black.opacity(0.18), lineWidth: 0.75))
                    .frame(width: 18, height: 18)
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 36)
        .background(isSelected ? DS.Colors.greenTint : DS.Colors.well, in: shape)
        .overlay {
            shape.strokeBorder(isSelected ? DS.Colors.green : DS.Colors.hair, lineWidth: isSelected ? 2 : 1)
        }
        .contentShape(shape)
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let frames = arrange(subviews, width: width)
        return CGSize(width: proposal.width ?? frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, width: bounds.width)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: .unspecified)
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        return subviews.map { subview in
            let size = subview.sizeThatFits(.unspecified)
            if origin.x > 0, origin.x + size.width > width {
                origin = CGPoint(x: 0, y: origin.y + rowHeight + spacing)
                rowHeight = 0
            }
            defer {
                origin.x += size.width + spacing
                rowHeight = max(rowHeight, size.height)
            }
            return CGRect(origin: origin, size: size)
        }
    }
}

private extension StripEffect.Style {
    var summary: String {
        switch self {
        case .fade: "Melts smoothly from one colour into the next"
        case .jump: "Switches colour in rhythmic steps"
        case .blink: "Pulses and flashes on and off"
        }
    }

    var symbol: String {
        switch self {
        case .fade: "circle.lefthalf.filled"
        case .jump: "arrow.right.arrow.left"
        case .blink: "bolt.fill"
        }
    }

    var tint: Color {
        switch self {
        case .fade: DS.Colors.purple
        case .jump: DS.Colors.cyan
        case .blink: DS.Colors.amber
        }
    }
}

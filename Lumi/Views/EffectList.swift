import SwiftUI

/// The controller's built-in effects, grouped by the way they move. Each one shows its colours.
struct EffectList: View {
    var selection: UInt8?
    var onSelect: (StripEffect) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(StripEffect.Style.allCases, id: \.self) { style in
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        RowIcon(systemName: style.symbol)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(style.rawValue)
                                .textRole(.heading)
                                .foregroundStyle(DS.Colors.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(style.summary)
                                .textRole(.caption)
                                .foregroundStyle(DS.Colors.inkMuted)
                        }
                    }

                    FlowLayout(spacing: 8) {
                        ForEach(StripEffect.all.filter { $0.style == style }) { effect in
                            Button { onSelect(effect) } label: {
                                HStack(spacing: 8) {
                                    HStack(spacing: -4) {
                                        ForEach(Array(effect.colours.enumerated()), id: \.offset) { _, colour in
                                            LightDot(colour: colour.color, size: 14)
                                        }
                                    }
                                    Text(effect.shortName).multilineTextAlignment(.leading)
                                }
                            }
                            .buttonStyle(ChoiceButtonStyle(isChosen: selection == effect.code))
                            .accessibilityLabel(effect.name)
                        }
                    }
                }
                .panel()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sensoryFeedback(.selection, trigger: selection)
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
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        return subviews.map { subview in
            var size = subview.sizeThatFits(.unspecified)
            // Very large words get a line of their own, and break if they need more.
            if size.width > width { size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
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
        case .blink: "Flashes on and off"
        }
    }

    var symbol: String {
        switch self {
        case .fade: "circle.lefthalf.filled"
        case .jump: "arrow.right.arrow.left"
        case .blink: "bolt.fill"
        }
    }
}

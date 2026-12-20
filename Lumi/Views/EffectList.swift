import SwiftUI

/// Each effect is a cut length of tape carrying the colours it runs through.
struct EffectList: View {
    var selection: UInt8?
    var onSelect: (StripEffect) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            ForEach(StripEffect.Style.allCases, id: \.self) { style in
                VStack(alignment: .leading, spacing: 8) {
                    Text(style.rawValue)
                        .font(.title3.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(style.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    FlowLayout(spacing: 10) {
                        ForEach(StripEffect.all.filter { $0.style == style }) { effect in
                            Button { onSelect(effect) } label: { segment(effect) }
                                .buttonStyle(PressStyle())
                                .accessibilityLabel(effect.name)
                                .accessibilityAddTraits(selection == effect.code ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func segment(_ effect: StripEffect) -> some View {
        let isSelected = selection == effect.code
        return HStack(spacing: 5) {
            ForEach(Array(effect.colours.enumerated()), id: \.offset) { _, colour in
                Circle()
                    .fill(RadialGradient(colors: [colour.color.mix(with: .white, by: 0.25), colour.color],
                                         center: .init(x: 0.38, y: 0.36), startRadius: 0, endRadius: 11))
                    .strokeBorder(.black.opacity(0.22), lineWidth: 1)
                    .frame(width: 20, height: 20)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 36)
        .background(
            LinearGradient(colors: [Color.tape.mix(with: .white, by: 0.06), Color.tape.mix(with: .black, by: 0.06)],
                           startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(.white, lineWidth: 2.5)
                    .padding(-4.5)
                    .shadow(color: effect.colours[0].color.opacity(0.65), radius: 6)
            }
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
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
                origin = CGPoint(x: 0, y: origin.y + rowHeight)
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
        case .fade: "Melts from one colour into the next"
        case .jump: "Switches colour in steps"
        case .blink: "Flashes on and off"
        }
    }
}

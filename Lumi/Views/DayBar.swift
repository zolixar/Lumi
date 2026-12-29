import SwiftUI

/// A 24-hour contribution-style LED timeline showing when an automation keeps the lights lit,
/// with rounded-square emitter cells, a live emerald current-time needle, and tabular-nums axis labels.
struct DayBar: View {
    var automation: Automation
    @Environment(\.colorScheme) private var scheme

    private var uses24Hour: Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        return !format.contains("a")
    }

    private var currentHourFraction: CGFloat {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: .now)
        let mins = Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        return CGFloat(mins / (24.0 * 60.0))
    }

    var body: some View {
        VStack(spacing: 6) {
            Canvas { context, size in
                let trackRect = CGRect(origin: .zero, size: size)
                let trackColor = scheme == .dark ? DS.Colors.wellDark : DS.Colors.wellLight
                let unlitCell = scheme == .dark ? Color.white.opacity(0.10) : Color(hex: 0x1C1C1E, opacity: 0.10)
                let trackStroke = scheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.06)

                context.fill(Path(roundedRect: trackRect, cornerRadius: 9), with: .color(trackColor))
                context.stroke(Path(roundedRect: trackRect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 9),
                               with: .color(trackStroke), lineWidth: 1)

                let insetX: CGFloat = 5
                let usableWidth = max(size.width - insetX * 2, 1)
                let pitch = usableWidth / 24
                let cellSize = min(max(pitch - 2.6, 5.5), 10)

                for hour in 0..<24 {
                    let cx = insetX + (CGFloat(hour) + 0.5) * pitch
                    let cellRect = CGRect(
                        x: cx - cellSize / 2,
                        y: (size.height - cellSize) / 2,
                        width: cellSize,
                        height: cellSize
                    )
                    let cellPath = Path(roundedRect: cellRect, cornerRadius: DS.Radius.heatmapCell)
                    if let litColour = colour(at: hour) {
                        context.fill(cellPath, with: .color(litColour.color))
                        context.stroke(
                            cellPath,
                            with: .color(.black.opacity(scheme == .dark ? 0.16 : 0.24)),
                            lineWidth: scheme == .dark ? 0.5 : 0.75
                        )
                    } else {
                        context.fill(cellPath, with: .color(unlitCell))
                    }
                }

                // Current-time indicator needle in semantic emerald green.
                let nowX = insetX + usableWidth * currentHourFraction
                var needle = Path()
                needle.move(to: CGPoint(x: nowX, y: 2))
                needle.addLine(to: CGPoint(x: nowX, y: size.height - 2))
                context.stroke(
                    needle,
                    with: .color(scheme == .dark ? DS.Colors.groundDark : DS.Colors.raisedLight),
                    style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                )
                context.stroke(
                    needle,
                    with: .color(DS.Colors.green),
                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
                )
            }
            .frame(height: 24)

            GeometryReader { proxy in
                ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                    Text(label(for: hour))
                        .fixedSize()
                        .alignmentGuide(.leading) { $0.width * CGFloat(hour) / 24 }
                        .frame(width: 0, alignment: .leading)
                        .offset(x: proxy.size.width * CGFloat(hour) / 24)
                }
            }
            .frame(height: 14)
            .font(DS.Font.rowMetric(11))
            .foregroundStyle(DS.Colors.inkFaint)
        }
        .opacity(automation.isEnabled ? 1 : 0.45)
        .accessibilityHidden(true)
    }

    private func label(for hour: Int) -> String {
        if uses24Hour { return "\(hour)" }
        switch hour {
        case 0, 24: return "12a"
        case 6: return "6a"
        case 12: return "12p"
        case 18: return "6p"
        default: return "\(hour)"
        }
    }

    private func colour(at hour: Int) -> RGB? {
        let start = automation.resolvedStart()
        let endRaw = automation.resolvedEnd()
        let middle = hour * 60 + 30
        let first = start / 60 * 60
        let end = automation.ending == .nothing ? 24 * 60 : endRaw
        let wraps = automation.ending != .nothing && end <= start

        let isStartSpan = wraps ? (middle >= first || middle < end) : (middle >= first && middle < max(end, first + 60))
        if isStartSpan {
            return automation.startLook.colours[hour % automation.startLook.colours.count]
        }
        if automation.ending == .change {
            let isAfterChange = wraps ? (middle >= end && middle < first) : (middle >= end)
            if isAfterChange {
                return automation.endLook.colours[hour % automation.endLook.colours.count]
            }
        }
        return nil
    }
}

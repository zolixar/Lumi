import SwiftUI

/// The 24 hours of a day, as lights along a dark groove. It is the same night in both themes, or pale light would look unlit
/// on paper. A line shows the time now.
struct DayBar: View {
    var automation: Automation
    /// The moment the line stands for.
    var now: Date
    @Environment(\.self) private var environment

    private var uses24Hour: Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? ""
        return !format.contains("a")
    }

    private var currentHourFraction: CGFloat {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        let mins = Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        return CGFloat(mins / (24.0 * 60.0))
    }

    var body: some View {
        VStack(spacing: 6) {
            Canvas { context, size in
                let bounds = CGRect(origin: .zero, size: size)
                let groove = Path(roundedRect: bounds, cornerRadius: size.height / 2)
                context.fill(groove, with: .color(DS.Wall.bottom))
                context.stroke(Path(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), cornerRadius: size.height / 2),
                               with: .color(DS.Wall.gleam.opacity(0.1)), lineWidth: 1)
                var glow = context
                glow.clip(to: groove)
                glow.addFilter(.blur(radius: 4))
                glow.opacity = 0.55

                let insetX: CGFloat = 8
                let usableWidth = max(size.width - insetX * 2, 1)
                let pitch = usableWidth / 24
                let cellSize = min(max(pitch - 4, 5), 9)

                for hour in 0..<24 {
                    let centre = CGPoint(x: insetX + (CGFloat(hour) + 0.5) * pitch, y: size.height / 2)
                    let cell = CGRect(x: centre.x - cellSize / 2, y: centre.y - 7, width: cellSize, height: 14)
                    if let light = colour(at: hour)?.color {
                        glow.fill(Path(roundedRect: cell.insetBy(dx: -1, dy: -1), cornerRadius: cellSize / 2), with: .color(light))
                        context.fill(Path(roundedRect: cell, cornerRadius: cellSize / 2), with: .color(light))
                        context.stroke(Path(roundedRect: cell.insetBy(dx: 0.5, dy: 0.5), cornerRadius: cellSize / 2),
                                       with: .color(light.outline(on: DS.Wall.bottom, in: environment)), lineWidth: 1)
                    } else {
                        context.fill(Path(roundedRect: cell, cornerRadius: cellSize / 2), with: .color(DS.Wall.gleam.opacity(0.16)))
                    }
                }

                let nowX = insetX + usableWidth * currentHourFraction
                var now = Path()
                now.move(to: CGPoint(x: nowX, y: 2))
                now.addLine(to: CGPoint(x: nowX, y: size.height - 2))
                context.stroke(now, with: .color(DS.Wall.bottom), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                context.stroke(now, with: .color(DS.Wall.gleam), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            .frame(height: 26)

            GeometryReader { proxy in
                ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                    Text(label(for: hour))
                        .fixedSize()
                        .alignmentGuide(.leading) { $0.width * CGFloat(hour) / 24 }
                        .frame(width: 0, alignment: .leading)
                        .offset(x: proxy.size.width * CGFloat(hour) / 24)
                }
            }
            .frame(height: labelHeight)
            .textRole(.caption)
            .monospacedDigit()
            .foregroundStyle(DS.Colors.inkMuted)
        }
        .opacity(automation.isEnabled ? 1 : 0.6)
        .accessibilityHidden(true)
    }

    @ScaledMetric(relativeTo: .footnote) private var labelHeight: CGFloat = 16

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
        let start = automation.resolvedStart(on: now)
        let endRaw = automation.resolvedEnd(on: now)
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

import SwiftUI

/// A day as a length of LED tape, one LED an hour, lit while the automation has the lights on.
/// Includes a subtle copper hairline marking the current time of day and respects 12h / 24h locales.
struct DayBar: View {
    var automation: Automation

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
        VStack(spacing: 5) {
            Canvas { context, size in
                context.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 5), with: .color(.tape))
                let pitch = size.width / 24
                for hour in 0..<24 {
                    let box = CGRect(x: (CGFloat(hour) + 0.5) * pitch - 4.5, y: size.height / 2 - 4.5, width: 9, height: 9)
                    let litColour = colour(at: hour)
                    context.fill(Path(ellipseIn: box), with: .color(litColour?.color ?? Color(white: 0.64)))
                    context.stroke(Path(ellipseIn: box), with: .color(.black.opacity(0.2)), lineWidth: 0.5)
                }

                // Subtle copper needle showing the current time on the 24-hour strip.
                let nowX = size.width * currentHourFraction
                var needle = Path()
                needle.move(to: CGPoint(x: nowX, y: 0))
                needle.addLine(to: CGPoint(x: nowX, y: size.height))
                context.stroke(needle, with: .color(Color.skirting), lineWidth: 2.5)
                context.stroke(needle, with: .color(Color.accent), lineWidth: 1.4)
            }
            .frame(height: 22)

            // Each label sits under the moment it names: the left edge of that hour's LED.
            GeometryReader { proxy in
                ForEach([0, 6, 12, 18, 24], id: \.self) { hour in
                    Text(label(for: hour))
                        .fixedSize()
                        .alignmentGuide(.leading) { $0.width * CGFloat(hour) / 24 }
                        .frame(width: 0, alignment: .leading)
                        .offset(x: proxy.size.width * CGFloat(hour) / 24)
                }
            }
            .frame(height: 16)
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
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
        // An hour the automation starts in counts as lit, however late in it that is.
        let first = start / 60 * 60
        let end = automation.ending == .nothing ? 24 * 60 : endRaw
        let wraps = automation.ending != .nothing && end <= start

        let isStartSpan = wraps ? (middle >= first || middle < end) : (middle >= first && middle < max(end, first + 60))
        if isStartSpan {
            return automation.startLook.colours[hour % automation.startLook.colours.count]
        }
        if automation.ending == .change {
            // After the end transition, the lights remain on `endLook` for the rest of the day until next start.
            let isAfterChange = wraps ? (middle >= end && middle < first) : (middle >= end)
            if isAfterChange {
                return automation.endLook.colours[hour % automation.endLook.colours.count]
            }
        }
        return nil
    }
}

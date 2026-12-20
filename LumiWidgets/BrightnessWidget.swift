import SwiftUI
import WidgetKit

struct BrightnessWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "brightness", provider: SnapshotProvider()) { BrightnessWidgetView(entry: $0) }
            .configurationDisplayName("Brightness")
            .description("Dim or brighten your lights. On the Lock Screen it shows the level.")
            .supportedFamilies([.systemSmall, .accessoryCircular])
            .contentMarginsDisabled()
    }
}

private struct BrightnessWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family
    private var level: Int { entry.snapshot.light.isOn && !entry.snapshot.isMovieOn ? entry.snapshot.light.brightness : 0 }

    var body: some View {
        if family == .accessoryCircular {
            Gauge(value: Double(level), in: 0...100) {
                Image(systemName: "sun.max.fill")
            } currentValueLabel: {
                if level > 0 { Text("\(level)") } else { Image(systemName: entry.snapshot.isMovieOn ? "tv.fill" : "light.strip.2") }
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityLabel("Brightness")
            .accessibilityValue(entry.snapshot.brightnessText)
            .containerBackground(.clear, for: .widget)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Spacer(minLength: 0)
                if let problem = entry.problem {
                    Text(problem).font(.system(size: 17, weight: .semibold).width(.condensed))
                } else {
                    Text(entry.snapshot.brightnessText)
                        .font(.system(size: 38, weight: .semibold).width(.condensed).monospacedDigit())
                }
                LevelRamp(snapshot: entry.snapshot).frame(height: 52)
            }
            .shadow(color: .black.opacity(0.3), radius: 4)
            .foregroundStyle(.white)
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .changesInstantly()
            .containerBackground(for: .widget) { entry.snapshot.sample(ledCount: 3) }
        }
    }
}

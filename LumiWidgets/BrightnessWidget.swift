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
                    Text(problem)
                        .textRole(.heading)
                } else {
                    Text(entry.snapshot.brightnessText)
                        .textRole(.hero)
                        .monospacedDigit()
                        .widgetAccentable()
                }
                LevelRamp(snapshot: entry.snapshot).frame(height: 52)
            }
            .foregroundStyle(DS.Colors.ink)
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .onLitWall()
            .changesInstantly()
            .containerBackground(for: .widget) { entry.snapshot.sample(ledCount: 3) }
        }
    }
}

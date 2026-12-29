import SwiftUI
import WidgetKit

/// Lengths of tape whose LEDs are buttons.
struct ColoursWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "colours", provider: SnapshotProvider()) { ColoursWidgetView(entry: $0) }
            .configurationDisplayName("Colours")
            .description("Change the colour with one tap.")
            .supportedFamilies([.systemSmall, .systemMedium])
            .contentMarginsDisabled()
    }
}

private struct ColoursWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    private var rows: [[Swatch]] {
        if family == .systemMedium { return [Swatch.hues, Swatch.grid[1], Swatch.whites] }
        let nine = Swatch.hues + [Swatch.warmWhite]
        return stride(from: 0, to: 9, by: 3).map { Array(nine[$0..<$0 + 3]) }
    }

    var body: some View {
        VStack(spacing: family == .systemMedium ? 7 : 6) {
            if let problem = entry.problem {
                Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
            }
            ForEach(rows, id: \.self) { ColourRow(swatches: $0, snapshot: entry.snapshot) }
        }
        .padding(13)
        .changesInstantly()
        .containerBackground(for: .widget) {
            entry.snapshot.light.isOn
                ? DS.Colors.groundDark.mix(with: entry.snapshot.light.colour.color, by: 0.22)
                : DS.Colors.groundDark
        }
    }
}

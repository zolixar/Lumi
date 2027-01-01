import SwiftUI
import WidgetKit

/// Every colour is a button. Your quick colours come first.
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
        if family == .systemMedium { return [quick(8), Swatch.grid[1], Swatch.whites] }
        let nine = quick(9)
        return stride(from: 0, to: 9, by: 3).map { Array(nine[$0..<$0 + 3]) }
    }

    /// The quick colours, filled up with the usual ones, so the rows stay full.
    private func quick(_ count: Int) -> [Swatch] {
        let chosen = entry.snapshot.quickSwatches
        let usual = (Swatch.hues + [Swatch.white]).filter { swatch in !chosen.contains { $0.rgb == swatch.rgb } }
        return Array((chosen + usual).prefix(count))
    }

    var body: some View {
        VStack(spacing: family == .systemMedium ? 7 : 6) {
            if let problem = entry.problem {
                Text(problem).textRole(.secondary, weight: .semibold).foregroundStyle(DS.Colors.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { ColourRow(swatches: $0.element, snapshot: entry.snapshot) }
        }
        .padding(13)
        .changesInstantly()
        .containerBackground(DS.Colors.paper, for: .widget)
    }
}

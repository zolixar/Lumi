import AppIntents
import SwiftUI
import WidgetKit

struct ModesWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Modes"
    static let description = IntentDescription("Choose which modes to show.")

    @Parameter(title: "Modes", size: [.systemMedium: 4, .systemLarge: 6]) var modes: [PresetEntity]?
}

/// Turns on a mode with one tap.
struct ModesWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "modes", intent: ModesWidgetIntent.self, provider: Provider()) { ModesWidgetView(entry: $0) }
            .configurationDisplayName("Modes")
            .description("Turn on your favourite modes. The large size adds movie mode.")
            .supportedFamilies([.systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }

    private struct Provider: AppIntentTimelineProvider {
        func placeholder(in context: Context) -> SnapshotEntry { entry(.sample, ModesWidgetIntent(), context) }

        func snapshot(for configuration: ModesWidgetIntent, in context: Context) async -> SnapshotEntry {
            entry(.load(), configuration, context)
        }

        func timeline(for configuration: ModesWidgetIntent, in context: Context) async -> Timeline<SnapshotEntry> {
            let snapshot = Snapshot.load()
            return SnapshotEntry.timeline(snapshot, modes: entry(snapshot, configuration, context).modes)
        }

        /// The chosen modes, or the first ones in the app. Deleted modes drop out.
        private func entry(_ snapshot: Snapshot, _ configuration: ModesWidgetIntent, _ context: Context) -> SnapshotEntry {
            let chosen = (configuration.modes ?? []).compactMap { mode in snapshot.presets.first { $0.id == mode.id } }
            let count = context.family == .systemLarge ? 6 : 4
            return SnapshotEntry(date: .now, snapshot: snapshot, modes: Array((chosen.isEmpty ? snapshot.presets : chosen).prefix(count)))
        }
    }
}

private struct ModesWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(spacing: 9) {
            if let problem = entry.problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .textRole(.secondary, weight: .medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if family == .systemLarge {
                Button(intent: SetMovieIntent(!entry.snapshot.isMovieOn)) {
                    Tile(name: "Movie mode", symbol: "tv.fill", sample: LookSample(colours: Snapshot.picture, ledCount: 7),
                         isOn: entry.snapshot.isMovieOn)
                }
            }
            ForEach(Array(stride(from: 0, to: entry.modes.count, by: 2)), id: \.self) { row in
                HStack(spacing: 9) {
                    ForEach(entry.modes[row..<min(row + 2, entry.modes.count)]) { preset in
                        Button(intent: ApplyModeIntent(preset)) {
                            Tile(name: preset.name, symbol: preset.symbol, sample: .tile(preset.look), isOn: entry.snapshot.isOn(preset))
                        }
                    }
                }
            }
        }
        .buttonStyle(SteadyStyle())
        .foregroundStyle(DS.Colors.ink)
        .padding(13)
        .changesInstantly()
        .containerBackground(DS.Colors.paper, for: .widget)
    }
}

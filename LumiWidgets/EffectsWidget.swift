import AppIntents
import SwiftUI
import WidgetKit

struct EffectsWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Effects"
    static let description = IntentDescription("Choose which effects to show.")

    @Parameter(title: "Effects", size: [.systemMedium: 4, .systemLarge: 8]) var effects: [EffectEntity]?
}

struct EffectsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "effects", intent: EffectsWidgetIntent.self, provider: Provider()) { EffectsWidgetView(entry: $0) }
            .configurationDisplayName("Effects")
            .description("Start a fade, jump or blink.")
            .supportedFamilies([.systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }

    struct Entry: TimelineEntry {
        let status: SnapshotEntry
        let effects: [StripEffect]
        var date: Date { status.date }
    }

    private struct Provider: AppIntentTimelineProvider {
        private static let usual: [UInt8] = [0x8a, 0x94, 0x93, 0x88, 0x89, 0x8d, 0x90, 0x95]

        func placeholder(in context: Context) -> Entry {
            Entry(status: SnapshotEntry(date: .now, snapshot: .sample), effects: effects(EffectsWidgetIntent(), context))
        }

        func snapshot(for configuration: EffectsWidgetIntent, in context: Context) async -> Entry {
            Entry(status: SnapshotEntry(date: .now, snapshot: .load()), effects: effects(configuration, context))
        }

        func timeline(for configuration: EffectsWidgetIntent, in context: Context) async -> Timeline<Entry> {
            let effects = effects(configuration, context), status = SnapshotEntry.timeline(.load())
            return Timeline(entries: status.entries.map { Entry(status: $0, effects: effects) }, policy: status.policy)
        }

        private func effects(_ configuration: EffectsWidgetIntent, _ context: Context) -> [StripEffect] {
            let chosen = (configuration.effects ?? []).map { UInt8(clamping: $0.id) }
            return (chosen.isEmpty ? Self.usual : chosen).prefix(context.family == .systemLarge ? 8 : 4).map(StripEffect.with(code:))
        }
    }
}

private struct EffectsWidgetView: View {
    var entry: EffectsWidget.Entry

    var body: some View {
        VStack(spacing: 9) {
            if let problem = entry.status.problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .textRole(.secondary, weight: .medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(Array(stride(from: 0, to: entry.effects.count, by: 2)), id: \.self) { row in
                HStack(spacing: 9) {
                    ForEach(entry.effects[row..<min(row + 2, entry.effects.count)]) { effect in
                        Button(intent: SetEffectIntent(effect)) {
                            Tile(name: effect.name, symbol: symbol(effect), sample: sample(effect), isOn: isOn(effect))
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

    private func sample(_ effect: StripEffect) -> LookSample {
        var sample = LookSample(colours: effect.colours, ledCount: max(3, min(effect.colours.count, 6)))
        sample.isCompact = true
        return sample
    }

    private func symbol(_ effect: StripEffect) -> String {
        switch effect.style {
        case .fade: "circle.lefthalf.filled"
        case .jump: "arrow.right.arrow.left"
        case .blink: "bolt.fill"
        }
    }

    private func isOn(_ effect: StripEffect) -> Bool {
        let snapshot = entry.status.snapshot
        return snapshot.light.isOn && !snapshot.isMovieOn && snapshot.light.mode == .effect && snapshot.light.effectCode == effect.code
    }
}

import AppIntents
import SwiftUI
import WidgetKit

struct ModeWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Mode"
    static let description = IntentDescription("Choose which mode to show.")

    @Parameter(title: "Mode") var mode: PresetEntity?
}

/// One mode as a big button. A second tap turns the lights off.
struct ModeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "mode", intent: ModeWidgetIntent.self, provider: Provider()) { entry in
            let preset = entry.modes.first ?? Preset.builtIns[2], isOn = entry.snapshot.isOn(preset)
            BigButton(name: preset.name, symbol: preset.symbol, sample: LookSample(preset.look), isOn: isOn, problem: entry.problem) { label in
                if isOn { Button(intent: SetLightsIntent(false)) { label } } else { Button(intent: ApplyModeIntent(preset)) { label } }
            }
        }
        .configurationDisplayName("One mode")
        .description("Your favourite mode as one big button. Tap again to turn the lights off.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
        .contentMarginsDisabled()
    }

    private struct Provider: AppIntentTimelineProvider {
        func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .sample) }

        func snapshot(for configuration: ModeWidgetIntent, in context: Context) async -> SnapshotEntry {
            let snapshot = Snapshot.load()
            return SnapshotEntry(date: .now, snapshot: snapshot, modes: modes(snapshot, configuration))
        }

        func timeline(for configuration: ModeWidgetIntent, in context: Context) async -> Timeline<SnapshotEntry> {
            let snapshot = Snapshot.load()
            return SnapshotEntry.timeline(snapshot, modes: modes(snapshot, configuration))
        }

        private func modes(_ snapshot: Snapshot, _ configuration: ModeWidgetIntent) -> [Preset] {
            let mode = snapshot.presets.first { $0.id == configuration.mode?.id }
                ?? snapshot.presets.first { $0.id == Preset.builtIns[2].id } ?? snapshot.presets.first
            return mode.map { [$0] } ?? []
        }
    }
}

struct MovieWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "movie", provider: SnapshotProvider()) { entry in
            BigButton(name: "Movie mode", symbol: "tv.fill", sample: LookSample(colours: Snapshot.picture, ledCount: 3),
                      isOn: entry.snapshot.isMovieOn, problem: entry.problem) { label in
                Button(intent: SetMovieIntent(!entry.snapshot.isMovieOn)) { label }
            }
        }
        .configurationDisplayName("Movie mode")
        .description("Make your lights follow the picture on your Mac.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

/// A widget that is one button from edge to edge.
private struct BigButton<Content: View>: View {
    var name: String
    var symbol: String
    var sample: LookSample
    var isOn: Bool
    var problem: String?
    @ViewBuilder var button: (AnyView) -> Content
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .accessoryCircular {
            button(AnyView(ZStack {
                AccessoryWidgetBackground()
                Image(systemName: symbol).font(.title2)
                Circle().strokeBorder(lineWidth: 3).opacity(isOn ? 1 : 0)
            }))
            .buttonStyle(SteadyStyle())
            .accessibilityLabel(name)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            .containerBackground(.clear, for: .widget)
        } else {
            button(AnyView(
                VStack(alignment: .leading, spacing: 1) {
                    Spacer(minLength: 0)
                    Image(systemName: symbol).font(.title2).padding(.bottom, 5)
                    Text(problem ?? name)
                        .font(DS.Font.screenTitle(problem == nil ? 23 : 16))
                        .tracking(-0.5)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text(isOn ? "On" : "Off")
                        .font(DS.Font.rowLabel(13))
                        .foregroundStyle(isOn ? DS.Colors.greenLift : .white.opacity(0.65))
                        .opacity(problem == nil ? 1 : 0)
                }
                .shadow(color: .black.opacity(0.4), radius: 4)
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(.rect)
            ))
            .buttonStyle(SteadyStyle())
            .foregroundStyle(.white)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            .changesInstantly()
            .containerBackground(for: .widget) {
                // Dimmed while off, so a glance says which it is.
                sample.overlay(DS.Colors.groundDark.opacity(isOn ? 0 : 0.55))
            }
        }
    }
}

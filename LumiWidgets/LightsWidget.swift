import SwiftUI
import WidgetKit

/// The strip as it is now, with its switch.
struct LightsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "lights", provider: SnapshotProvider()) { LightsWidgetView(entry: $0) }
            .configurationDisplayName("Lights")
            .description("See your lights and switch them on or off.")
            .supportedFamilies([.systemSmall, .accessoryCircular])
            .contentMarginsDisabled()
    }
}

private struct LightsWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if family == .accessoryCircular {
            Button(intent: SetLightsIntent(!entry.snapshot.isLit)) {
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: entry.snapshot.isLit ? "light.strip.2.fill" : "light.strip.2").font(.title2)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(switchLabel)
            .containerBackground(.clear, for: .widget)
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.problem ?? entry.snapshot.title)
                        .font(DS.Font.screenTitle(entry.problem == nil ? 23 : 16))
                        .tracking(-0.5)
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)
                    if entry.problem == nil, entry.snapshot.light.isOn, !entry.snapshot.isMovieOn {
                        Text("\(entry.snapshot.light.brightness)%")
                            .font(DS.Font.rowMetric(13.5))
                            .foregroundStyle(.white.opacity(0.82))
                    }
                }
                .shadow(color: .black.opacity(0.35), radius: 4)
                Spacer(minLength: 0)
                // Not a Toggle: that stays faded after a press, showing the previous state.
                Button(intent: SetLightsIntent(!entry.snapshot.isLit)) { Rocker(isOn: entry.snapshot.isLit) }
                    .buttonStyle(SteadyStyle())
                    .accessibilityLabel(switchLabel)
            }
            .foregroundStyle(.white)
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .changesInstantly()
            .containerBackground(for: .widget) { background }
        }
    }

    private var switchLabel: String { entry.snapshot.isLit ? "Turn lights off" : "Turn lights on" }

    private var background: some View { entry.snapshot.sample(ledCount: 3) }
}

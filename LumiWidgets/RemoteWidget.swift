import SwiftUI
import WidgetKit

/// The whole remote: switch, brightness, colours and modes.
struct RemoteWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "remote", provider: SnapshotProvider()) { RemoteWidgetView(entry: $0) }
            .configurationDisplayName("Remote")
            .description("Switch, brightness, colours and your first four modes in one place.")
            .supportedFamilies([.systemLarge])
            .contentMarginsDisabled()
    }
}

private struct RemoteWidgetView: View {
    var entry: SnapshotEntry
    private var snapshot: Snapshot { entry.snapshot }

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .bottom) {
                Text(entry.problem ?? snapshot.title)
                    .font(DS.Font.screenTitle(25))
                    .tracking(-0.6)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .shadow(color: .black.opacity(0.35), radius: 4)
                Spacer()
                Button(intent: SetLightsIntent(!snapshot.isLit)) { Rocker(isOn: snapshot.isLit) }
                    .buttonStyle(SteadyStyle())
                    .accessibilityLabel(snapshot.isLit ? "Turn lights off" : "Turn lights on")
            }
            .frame(maxHeight: .infinity, alignment: .bottom)

            HStack(alignment: .bottom, spacing: 10) {
                LevelRamp(snapshot: snapshot)
                Text(snapshot.brightnessText)
                    .font(DS.Font.metric(19))
                    .frame(width: 60, alignment: .trailing)
            }
            .frame(height: 42)

            ColourRow(swatches: Swatch.hues, snapshot: snapshot).frame(height: 44)

            VStack(spacing: 9) {
                ForEach([0, 2], id: \.self) { row in
                    HStack(spacing: 9) {
                        ForEach(snapshot.presets.dropFirst(row).prefix(2)) { preset in
                            Button(intent: ApplyModeIntent(preset)) {
                                Tile(name: preset.name, symbol: preset.symbol, sample: .tile(preset.look), isOn: snapshot.isOn(preset))
                            }
                        }
                    }
                }
            }
            .buttonStyle(SteadyStyle())
            .frame(height: 119)
        }
        .foregroundStyle(.white)
        .padding(14)
        .changesInstantly()
        .containerBackground(for: .widget) {
            ZStack {
                snapshot.sample(ledCount: 6)
                // Settles the glow behind the buttons into deep graphite (#1F1F23).
                LinearGradient(stops: [.init(color: .clear, location: 0.2), .init(color: DS.Colors.groundDark.opacity(0.88), location: 0.5)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

extension Snapshot {
    var brightnessText: String { isMovieOn ? "Auto" : light.isOn ? "\(light.brightness)%" : "Off" }
}

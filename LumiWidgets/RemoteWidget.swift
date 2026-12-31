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
                    .textRole(.title)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                Spacer()
                Button(intent: SetLightsIntent(!snapshot.isLit)) { Rocker(isOn: snapshot.isLit) }
                    .buttonStyle(SteadyStyle())
                    .accessibilityLabel(snapshot.isLit ? "Turn lights off" : "Turn lights on")
            }
            .frame(maxHeight: .infinity, alignment: .bottom)

            HStack(spacing: 10) {
                LevelBar(snapshot: snapshot, height: 34)
                Text(snapshot.brightnessText)
                    .textRole(.heading)
                    .monospacedDigit()
                    .frame(width: 60, alignment: .trailing)
            }
            .frame(height: 42)

            ColourRow(swatches: snapshot.quickSwatches, snapshot: snapshot).frame(height: 44)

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
        .foregroundStyle(DS.Colors.ink)
        .padding(14)
        .onLitWall()
        .changesInstantly()
        .containerBackground(for: .widget) {
            ZStack {
                snapshot.sample(ledCount: 6)
                // Darkens the wall behind the buttons, so they stand out from the light.
                LinearGradient(stops: [.init(color: DS.Wall.bottom.opacity(0), location: 0.08), .init(color: DS.Wall.bottom.opacity(0.88), location: 0.45)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

extension Snapshot {
    var brightnessText: String { isMovieOn ? "Auto" : light.isOn ? "\(light.brightness)%" : "Off" }
}

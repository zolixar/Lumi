import SwiftUI

/// Offline city/coordinate picker for Sunrise, Sunset, and Follow the Sun schedules.
struct LocationSettingsView: View {
    @State private var selected: SolarLocation? = SolarLocation.load()
    @State private var locator = OneShotLocationHelper()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let loc = selected {
                    let sunrise = SolarTime.sunrise(on: .now, latitude: loc.latitude, longitude: loc.longitude)
                    let sunset = SolarTime.sunset(on: .now, latitude: loc.latitude, longitude: loc.longitude)

                    VStack(alignment: .leading, spacing: 8) {
                        DSEyebrow(title: "Today in \(loc.name)")
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            HStack(spacing: 12) {
                                TintedIconTile(systemName: "sunrise.fill", color: DS.Colors.amber, size: 32, iconSize: 15)
                                Text("Sunrise")
                                    .font(DS.Font.rowLabel(14.5))
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer()
                                Text(sunrise.map(Automation.time) ?? "—")
                                    .font(DS.Font.rowMetric(14.5))
                                    .foregroundStyle(DS.Colors.inkMuted)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)

                            Rectangle()
                                .fill(DS.Colors.hairSoft)
                                .frame(height: 1)
                                .padding(.leading, 60)

                            HStack(spacing: 12) {
                                TintedIconTile(systemName: "sunset.fill", color: DS.Colors.catOrange, size: 32, iconSize: 15)
                                Text("Sunset")
                                    .font(DS.Font.rowLabel(14.5))
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer()
                                Text(sunset.map(Automation.time) ?? "—")
                                    .font(DS.Font.rowMetric(14.5))
                                    .foregroundStyle(DS.Colors.inkMuted)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                        .topLitCard(radius: DS.Radius.card)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        locator.requestCurrentLocation { found in
                            choose(found)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            TintedIconTile(systemName: "location.fill", color: DS.Colors.blue, size: 32, iconSize: 15)
                            Text("Use current location once")
                                .font(DS.Font.rowLabel(14.5))
                                .foregroundStyle(DS.Colors.ink)
                            Spacer()
                            if locator.isLocating { ProgressView() }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .topLitCard(radius: DS.Radius.card)
                    }
                    .buttonStyle(PressStyle())

                    if let error = locator.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(DS.Colors.amberText)
                            .padding(.horizontal, 4)
                    }

                    Text("Lumi calculates sunrise and sunset completely offline on your device and never tracks your location in the background.")
                        .font(.caption)
                        .foregroundStyle(DS.Colors.inkFaint)
                        .padding(.horizontal, 4)
                }

                VStack(alignment: .leading, spacing: 8) {
                    DSEyebrow(title: "Cities")
                        .padding(.horizontal, 4)

                    VStack(spacing: 0) {
                        ForEach(Array(SolarLocation.presets.enumerated()), id: \.element.name) { index, city in
                            Button { choose(city) } label: {
                                HStack {
                                    Text(city.name)
                                        .font(DS.Font.rowLabel(14.5))
                                        .foregroundStyle(DS.Colors.ink)
                                    Spacer()
                                    if selected?.name == city.name {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 19))
                                            .foregroundStyle(DS.Colors.green)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 13)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if index < SolarLocation.presets.count - 1 {
                                Rectangle()
                                    .fill(DS.Colors.hairSoft)
                                    .frame(height: 1)
                                    .padding(.leading, 16)
                            }
                        }
                    }
                    .topLitCard(radius: DS.Radius.card)
                }
            }
            .padding(20)
        }
        .background(DS.Colors.ground.ignoresSafeArea())
        .navigationTitle("Solar location")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
                    .fontWeight(.semibold)
            }
        }
    }

    private func choose(_ loc: SolarLocation) {
        selected = loc
        SolarLocation.save(loc)
        WidgetBridge.publish()
        Task { await MacLink.shared.syncConfigQuietly() }
    }
}

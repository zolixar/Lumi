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
                        GroupLabel(title: "Today in \(loc.name)")
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            HStack(spacing: 12) {
                                RowIcon(systemName: "sunrise.fill")
                                Text("Sunrise")
                                    .textRole(.row)
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer()
                                Text(sunrise.map(Automation.time) ?? "—")
                                    .textRole(.body)
                                    .monospacedDigit()
                                    .foregroundStyle(DS.Colors.inkMuted)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)

                            RowDivider(isIndented: true)

                            HStack(spacing: 12) {
                                RowIcon(systemName: "sunset.fill")
                                Text("Sunset")
                                    .textRole(.row)
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer()
                                Text(sunset.map(Automation.time) ?? "—")
                                    .textRole(.body)
                                    .monospacedDigit()
                                    .foregroundStyle(DS.Colors.inkMuted)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                        .paperCard(radius: DS.Radius.list)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        locator.requestCurrentLocation { found in
                            choose(found)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            RowIcon(systemName: "location.fill")
                            Text("Use current location once")
                                .textRole(.row)
                                .foregroundStyle(DS.Colors.ink)
                            Spacer()
                            if locator.isLocating { ProgressView() }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .paperCard(radius: DS.Radius.list)
                    }
                    .buttonStyle(PressStyle())

                    if let error = locator.errorMessage {
                        Text(error)
                            .textRole(.caption)
                            .foregroundStyle(DS.Colors.alert)
                            .padding(.horizontal, 4)
                    }

                    Text("Lumi calculates sunrise and sunset completely offline on your device and never tracks your location in the background.")
                        .textRole(.caption)
                        .foregroundStyle(DS.Colors.inkMuted)
                        .padding(.horizontal, 4)
                }

                VStack(alignment: .leading, spacing: 8) {
                    GroupLabel(title: "Cities")
                        .padding(.horizontal, 4)

                    VStack(spacing: 0) {
                        ForEach(Array(SolarLocation.presets.enumerated()), id: \.element.name) { index, city in
                            Button { choose(city) } label: {
                                HStack {
                                    Text(city.name)
                                        .textRole(.row)
                                        .foregroundStyle(DS.Colors.ink)
                                    Spacer()
                                    if selected?.name == city.name {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(.title3))
                                            .foregroundStyle(DS.Colors.signal)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 13)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if index < SolarLocation.presets.count - 1 {
                                RowDivider()
                            }
                        }
                    }
                    .paperCard(radius: DS.Radius.list)
                }
            }
            .padding(20)
        }
        .onCanvas()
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

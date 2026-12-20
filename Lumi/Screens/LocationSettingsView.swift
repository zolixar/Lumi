import SwiftUI

/// Offline city/coordinate picker for Sunrise, Sunset, and Follow the Sun schedules.
struct LocationSettingsView: View {
    @State private var selected: SolarLocation? = SolarLocation.load()
    @State private var locator = OneShotLocationHelper()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let loc = selected {
                let sunrise = SolarTime.sunrise(on: .now, latitude: loc.latitude, longitude: loc.longitude)
                let sunset = SolarTime.sunset(on: .now, latitude: loc.latitude, longitude: loc.longitude)
                Section("Today in \(loc.name)") {
                    HStack {
                        Label("Sunrise", systemImage: "sunrise.fill").foregroundStyle(RGB(255, 180, 85).color)
                        Spacer()
                        Text(sunrise.map(Automation.time) ?? "—").monospacedDigit()
                    }
                    HStack {
                        Label("Sunset", systemImage: "sunset.fill").foregroundStyle(RGB(255, 110, 60).color)
                        Spacer()
                        Text(sunset.map(Automation.time) ?? "—").monospacedDigit()
                    }
                }
                .listRowBackground(Color.panel)
            }

            Section {
                Button {
                    locator.requestCurrentLocation { found in
                        choose(found)
                    }
                } label: {
                    HStack {
                        Label("Use current location once", systemImage: "location.fill")
                        Spacer()
                        if locator.isLocating { ProgressView() }
                    }
                }
                if let error = locator.errorMessage {
                    Text(error).font(.caption).foregroundStyle(.orange)
                }
            } footer: {
                Text("Lumi calculates sunrise and sunset completely offline on your device and never tracks your location in the background.")
            }
            .listRowBackground(Color.panel)

            Section("Cities") {
                ForEach(SolarLocation.presets, id: \.name) { city in
                    Button {
                        choose(city)
                    } label: {
                        HStack {
                            Text(city.name).foregroundStyle(.white)
                            Spacer()
                            if selected?.name == city.name {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accent)
                            }
                        }
                    }
                }
            }
            .listRowBackground(Color.panel)
        }
        .scrollContentBackground(.hidden)
        .background(Color.skirting)
        .navigationTitle("Solar location")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
    }

    private func choose(_ loc: SolarLocation) {
        selected = loc
        SolarLocation.save(loc)
        WidgetBridge.publish()
        Task { await MacLink.shared.syncConfigQuietly() }
    }
}

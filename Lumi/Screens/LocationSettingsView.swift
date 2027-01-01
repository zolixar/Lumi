import SwiftUI

/// Offline city/coordinate picker for Sunrise, Sunset, and Follow the Sun schedules.
struct LocationSettingsView: View {
    @State private var selected: SolarLocation? = SolarLocation.load()
    @State private var locator = OneShotLocationHelper()
    @State private var search = ""
    @State private var isSearchOpen = false
    @State private var showsCoordinates = false
    @State private var latitude = ""
    @State private var longitude = ""
    @State private var isInvalid = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var cities: [SolarLocation.City] {
        SolarLocation.cities
            .filter { $0.matches(search) }
            .sorted { $0.location.name.localizedCompare($1.location.name) == .orderedAscending }
    }

    private var isSearching: Bool { !search.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        ScrollViewReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !isSearching {
                        if let selected { today(in: selected) }
                        other
                    }
                    list
                }
                .padding(20)
            }
            // High enough to stay clear of the keyboard.
            .onChange(of: showsCoordinates) { _, isOpen in
                if isOpen { withAnimation(reduceMotion ? nil : DS.Motion.slide) { page.scrollTo("coordinates", anchor: .init(x: 0.5, y: 0.2)) } }
            }
        }
        .onAppCanvas()
        .scrollDismissesKeyboard(.interactively)
        .searchable(text: $search, isPresented: $isSearchOpen, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search cities")
        .navigationTitle("Solar location")
        .navigationBarTitleDisplayMode(.inline)
        .doneButton()
        .onChange(of: latitude) { isInvalid = false }
        .onChange(of: longitude) { isInvalid = false }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                // For the search field too, which would lose its results if the search were closed.
                Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                    .fontWeight(.semibold)
            }
        }
    }

    private func today(in place: SolarLocation) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GroupLabel(title: "Today in \(place.name)").padding(.horizontal, 4)
            HStack(spacing: 12) {
                time("Sunrise", "sunrise.fill", SolarTime.sunrise(on: .now, latitude: place.latitude, longitude: place.longitude))
                time("Sunset", "sunset.fill", SolarTime.sunset(on: .now, latitude: place.latitude, longitude: place.longitude))
            }
        }
    }

    private func time(_ title: String, _ symbol: String, _ minutes: Int?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol)
                .textRole(.caption, weight: .medium)
                .foregroundStyle(DS.Colors.inkMuted)
            Text(minutes.map(Automation.time) ?? "None")
                .textRole(.metric)
                .foregroundStyle(DS.Colors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cloudCard(wash: DS.Colors.sigCoral, radius: DS.Radius.media)
        .accessibilityElement(children: .combine)
    }

    // MARK: Without a city

    private var other: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                Button {
                    locator.requestCurrentLocation { choose($0) }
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
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())

                RowDivider(isIndented: true)

                Button { showsCoordinates.toggle() } label: {
                    HStack(spacing: 12) {
                        RowIcon(systemName: "mappin.and.ellipse")
                        Text("Enter coordinates")
                            .textRole(.row)
                            .foregroundStyle(DS.Colors.ink)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(DS.Colors.inkMuted)
                            .rotationEffect(.degrees(showsCoordinates ? 180 : 0))
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityValue(showsCoordinates ? "Open" : "Closed")

                if showsCoordinates { coordinates.id("coordinates") }
            }
            .paperCard()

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
    }

    private var coordinates: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                coordinate("Latitude", example: "48.86", text: $latitude)
                coordinate("Longitude", example: "2.35", text: $longitude)
            }
            if isInvalid {
                Text("Latitude goes from −90 to 90 and longitude from −180 to 180. South and west are negative.")
                    .textRole(.caption)
                    .foregroundStyle(DS.Colors.alert)
            }
            Button("Use these coordinates") {
                if let place = SolarLocation(latitude: latitude, longitude: longitude) {
                    isInvalid = false
                    choose(place)
                } else {
                    isInvalid = true
                }
            }
            .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
            .disabled(latitude.isEmpty || longitude.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 16)
    }

    private func coordinate(_ title: String, example: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .textRole(.caption, weight: .medium)
                .foregroundStyle(DS.Colors.ink)
            TextField(example, text: text)
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
                .monospacedDigit()
                .field()
                .accessibilityLabel(title)
        }
    }

    // MARK: Cities

    private var list: some View {
        VStack(alignment: .leading, spacing: 8) {
            GroupLabel(title: isSearching ? "Results" : "Cities").padding(.horizontal, 4)
            if cities.isEmpty {
                Text("No city matches “\(search)”. Try the nearest large one, or clear the search and enter coordinates.")
                    .textRole(.secondary)
                    .foregroundStyle(DS.Colors.inkMuted)
                    .panel()
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(cities) { city in
                        Button { choose(city.location) } label: { row(city) }
                            .buttonStyle(PressStyle())
                            .accessibilityAddTraits(selected == city.location ? .isSelected : [])
                        if city.id != cities.last?.id { RowDivider() }
                    }
                }
                .paperCard()
            }
        }
    }

    private func row(_ city: SolarLocation.City) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(city.location.name)
                    .textRole(.row)
                    .foregroundStyle(DS.Colors.ink)
                Text(city.country)
                    .textRole(.caption)
                    .foregroundStyle(DS.Colors.inkMuted)
            }
            Spacer()
            if selected == city.location {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(.title3))
                    .foregroundStyle(DS.Colors.signal)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private func choose(_ place: SolarLocation) {
        selected = place
        search = ""
        isSearchOpen = false
        showsCoordinates = false
        SolarLocation.save(place)
        WidgetBridge.publish()
        Task { await MacLink.shared.syncConfigQuietly() }
    }
}

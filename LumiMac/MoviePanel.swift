import SwiftUI

struct MoviePanel: View {
    enum Tab: String, CaseIterable {
        case lights = "Lights"
        case movie = "Movie"
        case desk = "Desk"

        var icon: String {
            switch self {
            case .lights: "light.strip.2.fill"
            case .movie: "tv.fill"
            case .desk: "desktopcomputer"
            }
        }
    }

    @Bindable var movie: MovieMode
    var quit: () -> Void

    @State private var tab: Tab = .lights
    @State private var triggers = MacTriggers.shared

    private var strip: StripController { movie.strip }
    private var link: StripController.Link { strip.link }
    private var isFollowing: Bool { movie.isOn && link == .connected && !movie.captureFailed }

    private var displayedLight: LightState {
        if movie.isOn {
            return LightState(isOn: true, colour: movie.live, brightness: movie.brightness)
        }
        return strip.light
    }

    var body: some View {
        VStack(spacing: 0) {
            popoverHeader
            wallHeroCard
            tabBar
            ScrollView {
                VStack(spacing: 12) {
                    switch tab {
                    case .lights: lightsTab
                    case .movie: movieTab
                    case .desk: deskTab
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 10)
            }
            .frame(height: 372)

            footer
        }
        .frame(width: 348)
        // No background of its own: the popover is the system's glass, and only the cards are paper.
        .tint(DS.Colors.signal)
        .toggleStyle(InkToggleStyle())
        .onAppear {
            if movie.isOn { tab = .movie }
        }
    }

    // MARK: Header

    private var popoverHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: movie.isOn ? "tv.fill" : "light.strip.2.fill")
            Text("lumi")
            Spacer()
            HStack(spacing: 4) {
                StatusDot(isActive: link == .connected)
                Text(headerTelemetry)
                    .textRole(.secondary)
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.inkMutedOnGlass)
            }
        }
        .textRole(.heading)
        .foregroundStyle(DS.Colors.ink)
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private var headerTelemetry: String {
        if movie.isOn { return "movie live" }
        return switch link {
        case .connected: strip.light.isOn ? "on · \(strip.light.brightness)%" : "connected"
        case .searching: "searching"
        case .notFound: "not found"
        case .disconnected: "ready"
        case .bluetoothOff: "bt off"
        case .notAllowed: "bt denied"
        }
    }

    // MARK: The Wall

    private var wallHeroCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer(minLength: 42)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(headerTitle)
                        .textRole(.title)
                        .foregroundStyle(DS.Colors.ink)
                        .lineLimit(1)
                    Text(statusSubtitle)
                        .textRole(.secondary)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.inkMutedOnGlass)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Group {
                    if tab == .movie || movie.isOn {
                        Toggle("Movie mode", isOn: Binding(get: { movie.isOn }, set: { on in
                            if on { movie.start() } else { Task { await movie.stop() } }
                        }))
                    } else {
                        Toggle("Lights", isOn: Binding(get: { strip.light.isOn }, set: { on in
                            movie.applyFromMac { $0.setPower(on) }
                        }))
                    }
                }
                .labelsHidden()
            }

            if let endsAt = strip.sleepTimerEndsAt {
                HStack(spacing: 6) {
                    Image(systemName: "moon.zzz.fill")
                    Text("Fading off \(Text(endsAt, style: .timer))").monospacedDigit()
                    Spacer()
                    Button("Cancel") { strip.cancelSleepTimer() }
                        .buttonStyle(.plain)
                        .fontWeight(.semibold)
                }
                .textRole(.secondary, weight: .medium)
                .foregroundStyle(DS.Colors.ink)
                .wallChip()
            }

            if movie.needsPermission {
                Button("Open System Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                }
                .buttonStyle(PrimaryButtonStyle(size: .compact))
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 13)
        .background {
            WallView(light: displayedLight, isLive: movie.isOn ? isFollowing : (link == .connected), tapeY: 22)
        }
        .onLitWall()
        .pictureTile()
        .padding(.horizontal, 12)
    }

    private var headerTitle: String {
        if movie.isOn { return movie.isAudioReactive ? "Movie + Music" : "Movie mode" }
        if !strip.light.isOn { return "Lights off" }
        switch strip.light.mode {
        case .colour:
            return movie.presets.first { $0.look.matches(strip.light.look) }?.name ?? Swatch.name(for: strip.light.colour)
        case .effect:
            return strip.light.effect.name
        case .scene:
            return strip.light.scene.name
        }
    }

    private var statusSubtitle: String {
        if movie.needsPermission {
            return "Allow Screen & System Audio Recording in System Settings, then reopen Lumi."
        }
        if movie.isOn {
            if movie.captureFailed { return "Can’t read the screen. Retrying…" }
            if movie.isScreenDark { return "Screen looks dark — streaming apps may block capture." }
            return switch link {
            case .connected: "Following \(movie.displays.first { $0.id == movie.displayID }?.name ?? "your display")"
            case .searching: "Looking for your strip…"
            case .notFound, .disconnected: "Strip busy — disconnect on iPhone to hand it over."
            case .bluetoothOff: "Bluetooth is off."
            case .notAllowed: "Allow Bluetooth in System Settings."
            }
        }
        return switch link {
        case .connected:
            strip.light.isOn ? "\(strip.light.brightness)% brightness" : "Connected to \(strip.connectedStripName ?? "ELK-BLEDOM")"
        case .searching: "Connecting to your strip…"
        case .notFound: "Can’t reach strip. Close other Bluetooth apps if open."
        case .disconnected: "Ready · Connects on tap"
        case .bluetoothOff: "Bluetooth is off"
        case .notAllowed: "Allow Bluetooth in System Settings"
        }
    }

    // MARK: Tab Bar

    private var tabBar: some View {
        SegmentedControl(
            options: Tab.allCases.map { .init(value: $0, title: $0.rawValue, icon: $0.icon) },
            selection: $tab
        )
        .padding(.horizontal, 12)
        .padding(.top, 10)
    }

    // MARK: Lights Tab

    private var lightsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Brightness
            macCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Brightness", systemImage: "sun.max.fill")
                            .textRole(.row)
                            .foregroundStyle(DS.Colors.ink)
                        Spacer()
                        Text("\(strip.light.brightness)%")
                            .textRole(.body)
                            .monospacedDigit()
                            .foregroundStyle(DS.Colors.inkMuted)
                    }
                    Slider(value: Binding(get: { Double(strip.light.brightness) }, set: { v in
                        let pct = Int(v.rounded())
                        movie.applyFromMac { $0.setBrightness(pct) }
                    }), in: 1...100)
                    .tint(strip.light.isOn ? strip.light.colour.color : DS.Colors.inkMuted)
                }
            }

            // Quick Colours (Hues + Warm White + White)
            macCard {
                VStack(alignment: .leading, spacing: 9) {
                    GroupLabel(title: "Quick colours")
                    let quickSwatches = Swatch.hues + [Swatch.warmWhite, Swatch.white]
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 5), spacing: 7) {
                        ForEach(quickSwatches) { swatch in
                            Button {
                                movie.applyFromMac { $0.setColour(swatch.rgb, animated: true) }
                            } label: {
                                ColourCapsule(
                                    colour: swatch.rgb.color,
                                    isSelected: !movie.isOn && strip.light.isOn && strip.light.mode == .colour && strip.light.colour == swatch.rgb
                                )
                            }
                            .buttonStyle(PressStyle())
                            .help(swatch.name)
                            .accessibilityLabel(swatch.name)
                        }
                    }
                }
            }

            // Synced Modes
            macCard {
                VStack(alignment: .leading, spacing: 9) {
                    GroupLabel(title: "Modes")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(movie.presets.prefix(8)) { preset in
                            choice(preset.name, symbol: preset.symbol, colour: preset.look.colours[0].color,
                                   isOn: !movie.isOn && strip.light.isOn && preset.look.matches(strip.light.look)) {
                                movie.applyFromMac { $0.apply(preset.look) }
                            }
                        }
                    }
                }
            }

            // Living Light Scenes
            macCard {
                VStack(alignment: .leading, spacing: 9) {
                    GroupLabel(title: "Living light")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(AmbientScene.allCases) { scene in
                            choice(scene.name, symbol: scene.symbol, colour: scene.colours[0].color,
                                   isOn: !movie.isOn && strip.light.isOn && strip.light.mode == .scene && strip.light.scene == scene) {
                                movie.applyFromMac { $0.setScene(scene) }
                            }
                        }
                    }
                }
            }

            // Sleep Timer & Circadian
            macCard {
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        GroupLabel(title: "Sleep timer")
                        Spacer()
                        if strip.sleepTimerEndsAt != nil {
                            Button("Cancel") { strip.cancelSleepTimer() }
                                .buttonStyle(SecondaryButtonStyle(size: .compact))
                        }
                    }
                    HStack(spacing: 7) {
                        ForEach([15, 30, 60], id: \.self) { mins in
                            Button("\(mins) min") {
                                movie.applyFromMac { $0.startSleepTimer(minutes: mins) }
                            }
                            .buttonStyle(SecondaryButtonStyle(size: .compact, fillsWidth: true))
                        }
                    }
                    if triggers.showFollowSun {
                        line
                        let reading = CircadianLighting.reading()
                        triggerToggle("Follow the Sun",
                                      detail: "\(reading.phase) · \(String(reading.kelvin))K · \(reading.brightness)%",
                                      isOn: $triggers.circadianEnabled)
                    }
                }
            }
        }
    }

    // MARK: Movie & Audio Tab

    private var movieTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            if movie.isScreenDark {
                WarningNote(text: "The screen appears completely black. Some streaming apps and browsers block screen capture (DRM). Try Firefox, Chrome, or raise Dark floor below.")
            }

            macCard {
                VStack(spacing: 12) {
                    if movie.displays.count > 1 {
                        row("Display") {
                            Picker("Display", selection: Binding(get: { movie.displayID }, set: { movie.follow($0) })) {
                                ForEach(movie.displays) { Text($0.name).tag($0.id) }
                            }
                        }
                    }
                    row("Brightness", value: "\(movie.brightness)%") {
                        Slider(value: Binding(get: { Double(movie.brightness) }, set: { movie.brightness = Int($0.rounded()) }), in: 1...100)
                            .tint(DS.Colors.inkMuted)
                    }
                    row("Intensity", value: "\(movie.intensity)%") {
                        Slider(value: Binding(get: { Double(movie.intensity) }, set: { movie.intensity = Int($0.rounded()) }), in: 0...100)
                            .tint(DS.Colors.inkMuted)
                    }
                    row("Dark floor", value: movie.brightnessFloor == 0 ? "Off" : "\(movie.brightnessFloor)%") {
                        Slider(value: Binding(get: { Double(movie.brightnessFloor) }, set: { movie.brightnessFloor = Int($0.rounded()) }), in: 0...25)
                            .tint(DS.Colors.inkMuted)
                    }
                    row("Sampling") {
                        SegmentedControl(options: [
                            .init(value: MovieMode.SamplingZone.edges, title: "Edges"),
                            .init(value: MovieMode.SamplingZone.fullFrame, title: "Whole"),
                        ], selection: $movie.samplingZone)
                    }
                    row("Changes") {
                        SegmentedControl(options: [
                            .init(value: MovieMode.Reaction.gentle, title: "Gentle"),
                            .init(value: MovieMode.Reaction.adaptive, title: "Adaptive"),
                            .init(value: MovieMode.Reaction.quick, title: "Quick"),
                        ], selection: $movie.reaction)
                    }
                    row("When it ends") {
                        SegmentedControl(options: [
                            .init(value: MovieMode.Ending.previous, title: "Previous"),
                            .init(value: MovieMode.Ending.softWhite, title: "Soft white"),
                            .init(value: MovieMode.Ending.off, title: "Off"),
                        ], selection: $movie.ending)
                    }
                }
            }

            macCard {
                HStack(spacing: 8) {
                    RowIcon(systemName: "waveform")
                    triggerToggle("React to system audio", detail: "Pulses softly with music and soundtracks.",
                                  isOn: $movie.isAudioReactive)
                }
            }
        }
    }

    // MARK: Desk & Setup Tab

    private var deskTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            macCard {
                VStack(alignment: .leading, spacing: 11) {
                    GroupLabel(title: "Smart desk triggers")
                    triggerToggle("Follow Mac sleep & wake",
                                  detail: "Turns lights off on sleep/lock and restores on wake.",
                                  isOn: $triggers.followMacSleep)
                    line
                    triggerToggle("Auto Movie Mode for video",
                                  detail: "Starts automatically when IINA, VLC, Infuse, or TV goes fullscreen.",
                                  isOn: $triggers.autoMovieForVideoApps)
                    line
                    triggerToggle("Video call fill light",
                                  detail: "Switches to flattering neutral light whenever your camera turns on.",
                                  isOn: $triggers.cameraFillLight)
                    line
                    triggerToggle("Global shortcuts",
                                  detail: "⌃⌥⌘L toggles lights · ⌃⌥⌘M toggles Movie mode.",
                                  isOn: $triggers.hotkeysEnabled)
                    line
                    triggerToggle("Show Follow the Sun",
                                  detail: "Show circadian controls in the Lights tab.",
                                  isOn: $triggers.showFollowSun)
                }
            }

            if let next = movie.nextEvent {
                macCard {
                    HStack(spacing: 10) {
                        RowIcon(systemName: "clock.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            GroupLabel(title: "Next automation")
                            Text("\(next.look == nil ? "Lights off" : "Lights on") \(next.date.formatted(.relative(presentation: .named)))")
                                .textRole(.row)
                                .monospacedDigit()
                                .foregroundStyle(DS.Colors.ink)
                        }
                        Spacer()
                    }
                }
            }

            macCard {
                VStack(alignment: .leading, spacing: 10) {
                    triggerToggle("Open at login", detail: "Keeps Siri, Wi-Fi relay & schedules ready.",
                                  isOn: Binding(get: { movie.opensAtLogin }, set: { movie.setOpensAtLogin($0) }))

                    line
                    HStack {
                        Text("Accent colour")
                            .textRole(.row)
                            .foregroundStyle(DS.Colors.ink)
                        Spacer(minLength: 12)
                        AccentPicker().frame(width: 190)
                    }

                    if movie.hasApprovedPhone {
                        line
                        Button("Forget paired iPhone") { movie.forgetPhones() }
                            .buttonStyle(SecondaryButtonStyle(size: .compact, fillsWidth: true, isDestructive: true))
                    }
                }
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Text("⌃⌥⌘L lights · ⌃⌥⌘M movie")
            Spacer()
            Button("Quit", action: quit)
                .fontWeight(.medium)
                .buttonStyle(.plain)
        }
        .textRole(.secondary)
        .foregroundStyle(DS.Colors.inkMutedOnGlass)
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    // MARK: Helpers

    private func macCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(13)
            .paperCard()
    }

    private var line: some View { Rectangle().fill(DS.Colors.hairline).frame(height: 0.5) }

    private func choice(_ name: String, symbol: String, colour: Color, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                LightDot(colour: colour)
                Image(systemName: symbol).foregroundStyle(DS.Colors.inkMuted).accessibilityHidden(true)
                Text(name).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(ChoiceButtonStyle(isChosen: isOn, fillsWidth: true))
    }

    private func triggerToggle(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .textRole(.row)
                    .foregroundStyle(DS.Colors.ink)
                Text(detail)
                    .textRole(.secondary)
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.inkMuted)
            }
        }
    }

    private func row(_ title: String, value: String? = nil, @ViewBuilder control: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .textRole(.row)
                    .foregroundStyle(DS.Colors.ink)
                Spacer()
                if let value {
                    Text(value)
                        .textRole(.body)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.inkMuted)
                }
            }
            control().labelsHidden().frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A quick colour, in full. The chosen one draws back inside a ring of ink.
private struct ColourCapsule: View {
    var colour: Color
    var isSelected: Bool
    @Environment(\.self) private var environment

    var body: some View {
        Capsule()
            .fill(colour)
            .overlay(Capsule().strokeBorder(colour.outline(on: DS.Colors.paper, in: environment)))
            .padding(isSelected ? 4 : 0)
            .overlay(Capsule().strokeBorder(DS.Colors.ink, lineWidth: 2).opacity(isSelected ? 1 : 0))
            .frame(height: 28)
            .contentShape(Capsule())
            .motion(DS.Motion.press, value: isSelected)
    }
}

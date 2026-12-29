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
    @Environment(\.colorScheme) private var scheme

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
        .background(DS.Colors.ground)
        .overlay {
            if scheme == .dark {
                // Section 11 macOS Popover Double Rim
                RoundedRectangle(cornerRadius: DS.Radius.popover, style: .continuous)
                    .strokeBorder(.white.opacity(0.17), lineWidth: 1)
                    .overlay {
                        RoundedRectangle(cornerRadius: DS.Radius.popover - 1, style: .continuous)
                            .strokeBorder(.white.opacity(0.08), lineWidth: 1)
                            .padding(1)
                    }
                    .allowsHitTesting(false)
            } else {
                RoundedRectangle(cornerRadius: DS.Radius.popover, style: .continuous)
                    .strokeBorder(.black.opacity(0.09), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .onAppear {
            if movie.isOn { tab = .movie }
        }
    }

    // MARK: Section 11 Popover Header (monospace wordmark + telemetry)

    private var popoverHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: movie.isOn ? "tv.fill" : "light.strip.2.fill")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(movie.isOn ? DS.Colors.cyan : (link == .connected ? DS.Colors.green : DS.Colors.inkMuted))
            Text("lumi")
                .font(DS.Font.wordmark(13))
                .tracking(-0.3)
                .foregroundStyle(DS.Colors.ink)
            Spacer()
            HStack(spacing: 5) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 6, height: 6)
                Text(headerTelemetry)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(DS.Colors.inkFaint)
            }
        }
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

    private var statusDotColor: Color {
        switch link {
        case .connected: movie.isOn ? DS.Colors.cyan : DS.Colors.green
        case .searching: DS.Colors.amber
        case .notFound, .bluetoothOff, .notAllowed: DS.Colors.red
        case .disconnected: DS.Colors.inkFaint
        }
    }

    // MARK: Always-Dark Live Wall Showcase Card

    private var wallHeroCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer(minLength: 42)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(headerTitle)
                        .font(DS.Font.cardTitle(18))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(statusSubtitle)
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                if tab == .movie || movie.isOn {
                    MacCapsuleSwitch(
                        isOn: Binding(get: { movie.isOn }, set: { on in
                            if on { movie.start() } else { Task { await movie.stop() } }
                        }),
                        label: "Movie mode"
                    )
                } else {
                    MacCapsuleSwitch(
                        isOn: Binding(get: { strip.light.isOn }, set: { on in
                            movie.applyFromMac { $0.setPower(on) }
                        }),
                        label: "Lights"
                    )
                }
            }

            if let endsAt = strip.sleepTimerEndsAt {
                HStack(spacing: 6) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DS.Colors.amber)
                    Text("Fading off \(Text(endsAt, style: .timer))")
                        .font(DS.Font.rowMetric(11.5))
                        .foregroundStyle(.white)
                    Spacer()
                    Button("Cancel") { strip.cancelSleepTimer() }
                        .buttonStyle(.plain)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.Colors.amber)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color(hex: 0x151517, opacity: 0.72), in: Capsule())
                .overlay(Capsule().strokeBorder(DS.Colors.amber.opacity(0.4), lineWidth: 1))
            }

            if movie.needsPermission {
                Button("Open System Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(DS.Colors.green, in: Capsule())
                .buttonStyle(.plain)
            }
        }
        .shadow(color: .black.opacity(0.38), radius: 5)
        .padding(.horizontal, 14)
        .padding(.bottom, 13)
        .background {
            WallView(light: displayedLight, isLive: movie.isOn ? isFollowing : (link == .connected), tapeY: 22)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .liquidGlassRim(radius: 20, intensity: 0.75)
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

    // MARK: Pill Segmented Tab Bar

    private var tabBar: some View {
        DSPillSegmentedControl(
            options: Tab.allCases.map { .init(value: $0, title: $0.rawValue, icon: $0.icon) },
            selection: $tab,
            compact: true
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
                            .font(DS.Font.rowLabel(12.5))
                            .foregroundStyle(DS.Colors.inkMuted)
                        Spacer()
                        Text("\(strip.light.brightness)%")
                            .font(DS.Font.rowMetric(12.5))
                            .foregroundStyle(DS.Colors.ink)
                    }
                    Slider(value: Binding(get: { Double(strip.light.brightness) }, set: { v in
                        let pct = Int(v.rounded())
                        movie.applyFromMac { $0.setBrightness(pct) }
                    }), in: 1...100)
                    .tint(strip.light.isOn ? strip.light.colour.color : DS.Colors.green)
                }
            }

            // Quick Colours (Hues + Warm White + Soft White)
            macCard {
                VStack(alignment: .leading, spacing: 9) {
                    DSEyebrow(title: "Quick colours")
                    let quickSwatches = Swatch.hues + [Swatch.warmWhite, Swatch.softWhite]
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 5), spacing: 7) {
                        ForEach(quickSwatches) { swatch in
                            let selected = !movie.isOn && strip.light.isOn && strip.light.mode == .colour && strip.light.colour == swatch.rgb
                            Button {
                                movie.applyFromMac { $0.setColour(swatch.rgb, animated: true) }
                            } label: {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(swatch.rgb.color)
                                    .frame(height: 28)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(selected ? DS.Colors.green : DS.Colors.hair, lineWidth: selected ? 2.2 : 1)
                                    }
                                    .shadow(color: selected ? swatch.rgb.color.opacity(0.55) : .clear, radius: 5)
                            }
                            .buttonStyle(.plain)
                            .help(swatch.name)
                        }
                    }
                }
            }

            // Synced Modes
            macCard {
                VStack(alignment: .leading, spacing: 9) {
                    DSEyebrow(title: "Modes")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(movie.presets.prefix(8)) { preset in
                            let active = !movie.isOn && strip.light.isOn && preset.look.matches(strip.light.look)
                            Button {
                                movie.applyFromMac { $0.apply(preset.look) }
                            } label: {
                                HStack(spacing: 7) {
                                    Circle()
                                        .fill(preset.look.colours[0].color)
                                        .frame(width: 9, height: 9)
                                    Image(systemName: preset.symbol)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(active ? DS.Colors.greenLift : DS.Colors.inkMuted)
                                    Text(preset.name)
                                        .font(DS.Font.rowLabel(12.5))
                                        .foregroundStyle(DS.Colors.ink)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(active ? DS.Colors.greenTint : DS.Colors.well,
                                            in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(active ? DS.Colors.green : DS.Colors.hair, lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Organic Living Light Scenes
            macCard {
                VStack(alignment: .leading, spacing: 9) {
                    DSEyebrow(title: "Living light")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(AmbientScene.allCases) { scene in
                            let active = !movie.isOn && strip.light.isOn && strip.light.mode == .scene && strip.light.scene == scene
                            Button {
                                movie.applyFromMac { $0.setScene(scene) }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: scene.symbol)
                                        .foregroundStyle(scene.colours[0].color)
                                        .font(.system(size: 11.5, weight: .semibold))
                                    Text(scene.name)
                                        .font(DS.Font.rowLabel(12))
                                        .foregroundStyle(DS.Colors.ink)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 7.5)
                                .background(active ? DS.Colors.greenTint : DS.Colors.well,
                                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(active ? DS.Colors.green : DS.Colors.hair, lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Sleep Timer & Circadian
            macCard {
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        DSEyebrow(title: "Sleep timer")
                        Spacer()
                        if strip.sleepTimerEndsAt != nil {
                            Button("Cancel") { strip.cancelSleepTimer() }
                                .buttonStyle(.plain)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .foregroundStyle(DS.Colors.destructive)
                        }
                    }
                    HStack(spacing: 7) {
                        ForEach([15, 30, 60], id: \.self) { mins in
                            Button("\(mins) min") {
                                movie.applyFromMac { $0.startSleepTimer(minutes: mins) }
                            }
                            .font(DS.Font.rowMetric(12))
                            .foregroundStyle(DS.Colors.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(DS.Colors.well, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(DS.Colors.hair, lineWidth: 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if triggers.showFollowSun {
                        Rectangle().fill(DS.Colors.hairSoft).frame(height: 1)
                        let reading = CircadianLighting.reading()
                        Toggle(isOn: $triggers.circadianEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Follow the Sun")
                                    .font(DS.Font.rowLabel(13.5))
                                    .foregroundStyle(DS.Colors.ink)
                                Text("\(reading.phase) · \(String(reading.kelvin))K · \(reading.brightness)%")
                                    .font(DS.Font.rowMetric(11.5))
                                    .foregroundStyle(DS.Colors.inkMuted)
                            }
                        }
                        .toggleStyle(MacCapsuleToggleStyle())
                    }
                }
            }
        }
    }

    // MARK: Movie & Audio Tab

    private var movieTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            if movie.isScreenDark {
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(DS.Colors.amber)
                    Text("The screen appears completely black. Some streaming apps and browsers block screen capture (DRM). Try Firefox, Chrome, or raise Dark floor below.")
                        .font(.caption)
                        .foregroundStyle(DS.Colors.ink)
                }
                .padding(11)
                .background(DS.Colors.amberTint, in: RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                        .strokeBorder(DS.Colors.amber.opacity(0.35), lineWidth: 1)
                }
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
                            .tint(DS.Colors.green)
                    }
                    row("Intensity", value: "\(movie.intensity)%") {
                        Slider(value: Binding(get: { Double(movie.intensity) }, set: { movie.intensity = Int($0.rounded()) }), in: 0...100)
                            .tint(DS.Colors.blue)
                    }
                    row("Dark floor", value: movie.brightnessFloor == 0 ? "Off" : "\(movie.brightnessFloor)%") {
                        Slider(value: Binding(get: { Double(movie.brightnessFloor) }, set: { movie.brightnessFloor = Int($0.rounded()) }), in: 0...25)
                            .tint(DS.Colors.amber)
                    }
                    row("Sampling") {
                        Picker("Sampling", selection: $movie.samplingZone) {
                            Text("Edges").tag(MovieMode.SamplingZone.edges)
                            Text("Whole").tag(MovieMode.SamplingZone.fullFrame)
                        }
                        .pickerStyle(.segmented)
                    }
                    row("Changes") {
                        Picker("Changes", selection: $movie.reaction) {
                            Text("Gentle").tag(MovieMode.Reaction.gentle)
                            Text("Adaptive").tag(MovieMode.Reaction.adaptive)
                            Text("Quick").tag(MovieMode.Reaction.quick)
                        }
                        .pickerStyle(.segmented)
                    }
                    row("When it ends") {
                        Picker("When it ends", selection: $movie.ending) {
                            Text("Previous").tag(MovieMode.Ending.previous)
                            Text("Soft white").tag(MovieMode.Ending.softWhite)
                            Text("Off").tag(MovieMode.Ending.off)
                        }
                        .pickerStyle(.segmented)
                    }
                }
            }

            macCard(highlighted: movie.isAudioReactive) {
                Toggle(isOn: $movie.isAudioReactive) {
                    HStack(spacing: 10) {
                        TintedIconTile(systemName: "waveform", color: DS.Colors.cyan, size: 30, iconSize: 13, cornerRadius: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("React to system audio")
                                .font(DS.Font.rowLabel(13.5))
                                .foregroundStyle(DS.Colors.ink)
                            Text("Pulses softly with music and soundtracks.")
                                .font(.caption)
                                .foregroundStyle(DS.Colors.inkMuted)
                        }
                    }
                }
                .toggleStyle(MacCapsuleToggleStyle())
            }
        }
    }

    // MARK: Desk & Setup Tab

    private var deskTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            macCard {
                VStack(alignment: .leading, spacing: 11) {
                    DSEyebrow(title: "Smart desk triggers")
                    triggerToggle("Follow Mac sleep & wake",
                                  detail: "Turns lights off on sleep/lock and restores on wake.",
                                  isOn: $triggers.followMacSleep)
                    Rectangle().fill(DS.Colors.hairSoft).frame(height: 1)
                    triggerToggle("Auto Movie Mode for video",
                                  detail: "Starts automatically when IINA, VLC, Infuse, or TV goes fullscreen.",
                                  isOn: $triggers.autoMovieForVideoApps)
                    Rectangle().fill(DS.Colors.hairSoft).frame(height: 1)
                    triggerToggle("Video call fill light",
                                  detail: "Switches to flattering neutral light whenever your camera turns on.",
                                  isOn: $triggers.cameraFillLight)
                    Rectangle().fill(DS.Colors.hairSoft).frame(height: 1)
                    triggerToggle("Global shortcuts",
                                  detail: "⌃⌥⌘L toggles lights · ⌃⌥⌘M toggles Movie mode.",
                                  isOn: $triggers.hotkeysEnabled)
                    Rectangle().fill(DS.Colors.hairSoft).frame(height: 1)
                    triggerToggle("Show Follow the Sun",
                                  detail: "Show circadian controls in the Lights tab.",
                                  isOn: $triggers.showFollowSun)
                }
            }

            if let next = movie.nextEvent {
                macCard {
                    HStack(spacing: 10) {
                        TintedIconTile(systemName: "clock.fill", color: DS.Colors.indigo, size: 30, iconSize: 13, cornerRadius: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            DSEyebrow(title: "Next automation")
                            Text("\(next.look == nil ? "Lights off" : "Lights on") \(next.date.formatted(.relative(presentation: .named)))")
                                .font(DS.Font.rowMetric(13))
                                .foregroundStyle(DS.Colors.ink)
                        }
                        Spacer()
                    }
                }
            }

            macCard {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle(isOn: Binding(get: { movie.opensAtLogin }, set: { movie.setOpensAtLogin($0) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Open at login")
                                .font(DS.Font.rowLabel(13.5))
                                .foregroundStyle(DS.Colors.ink)
                            Text("Keeps Siri, Wi-Fi relay & schedules ready.")
                                .font(.caption)
                                .foregroundStyle(DS.Colors.inkMuted)
                        }
                    }
                    .toggleStyle(MacCapsuleToggleStyle())

                    if movie.hasApprovedPhone {
                        Rectangle().fill(DS.Colors.hairSoft).frame(height: 1)
                        Button("Forget paired iPhone") { movie.forgetPhones() }
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(DS.Colors.destructive)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(DS.Colors.redTint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: Section 11 Popover Footer

    private var footer: some View {
        HStack {
            Text("⌃⌥⌘L lights · ⌃⌥⌘M movie")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(DS.Colors.inkFaint.opacity(0.75))
            Spacer()
            Button("quit", action: quit)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(DS.Colors.inkFaint)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.top, 2)
        .padding(.bottom, 12)
    }

    // MARK: Helpers

    private func macCard<Content: View>(highlighted: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(13)
            .topLitCard(radius: 18, highlighted: highlighted)
    }

    private func triggerToggle(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(DS.Font.rowLabel(13.5))
                    .foregroundStyle(DS.Colors.ink)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(DS.Colors.inkMuted)
            }
        }
        .toggleStyle(MacCapsuleToggleStyle())
    }

    private func row(_ title: String, value: String? = nil, @ViewBuilder control: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(DS.Font.rowLabel(12.5))
                    .foregroundStyle(DS.Colors.inkMuted)
                Spacer()
                if let value {
                    Text(value)
                        .font(DS.Font.rowMetric(12.5))
                        .foregroundStyle(DS.Colors.ink)
                }
            }
            control().labelsHidden().frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

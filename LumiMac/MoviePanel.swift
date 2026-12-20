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
            wallHeader
            tabBar
            ScrollView {
                VStack(spacing: 14) {
                    switch tab {
                    case .lights: lightsTab
                    case .movie: movieTab
                    case .desk: deskTab
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 16)
            }
            .frame(height: 392)
        }
        .frame(width: 364)
        .background(Color.skirting)
        .environment(\.colorScheme, .dark)
        .onAppear {
            if movie.isOn { tab = .movie }
        }
    }

    // MARK: Wall Hero

    private var wallHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Spacer(minLength: 56)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        statusDot
                        Text(headerTitle)
                            .font(.system(size: 26, weight: .semibold).width(.condensed))
                            .lineLimit(1)
                    }
                    Text(statusSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.82))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                if tab == .movie || movie.isOn {
                    Toggle("Movie mode", isOn: Binding(get: { movie.isOn }, set: { on in
                        if on { movie.start() } else { Task { await movie.stop() } }
                    }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .tint(.copper)
                } else {
                    Toggle("Lights", isOn: Binding(get: { strip.light.isOn }, set: { on in
                        movie.applyFromMac { $0.setPower(on) }
                    }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .tint(.copper)
                }
            }

            if let endsAt = strip.sleepTimerEndsAt {
                HStack(spacing: 6) {
                    Image(systemName: "moon.zzz.fill").font(.caption)
                    Text("Fading off \(Text(endsAt, style: .timer))")
                    Spacer()
                    Button("Cancel") { strip.cancelSleepTimer() }
                        .buttonStyle(.borderless)
                        .font(.caption.weight(.semibold))
                }
                .font(.caption.monospacedDigit())
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.black.opacity(0.32), in: Capsule())
                .padding(.top, 2)
            }

            if movie.needsPermission {
                Button("Open System Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                }
                .buttonStyle(.borderedProminent)
                .tint(.copper)
                .padding(.top, 4)
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.38), radius: 5)
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
        .background {
            WallView(light: displayedLight, isLive: movie.isOn ? isFollowing : (link == .connected), tapeY: 28)
        }
    }

    private var statusDot: some View {
        let color: Color = switch link {
        case .connected: movie.isOn ? .cyan : .green
        case .searching: .orange
        case .notFound, .bluetoothOff, .notAllowed: .red
        case .disconnected: .white.opacity(0.45)
        }
        return Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .shadow(color: color.opacity(0.8), radius: 4)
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
        HStack(spacing: 4) {
            ForEach(Tab.allCases, id: \.self) { item in
                Button {
                    withAnimation(.snappy(duration: 0.18)) { tab = item }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.icon).font(.caption.weight(.semibold))
                        Text(item.rawValue).font(.subheadline.weight(.medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(tab == item ? Color.white.opacity(0.14) : .clear,
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .foregroundStyle(tab == item ? .white : .white.opacity(0.65))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    // MARK: Lights Tab

    private var lightsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Brightness
            macCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Brightness", systemImage: "sun.max.fill").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Spacer()
                        Text("\(strip.light.brightness)%").font(.caption.monospacedDigit().weight(.semibold))
                    }
                    Slider(value: Binding(get: { Double(strip.light.brightness) }, set: { v in
                        let pct = Int(v.rounded())
                        movie.applyFromMac { $0.setBrightness(pct) }
                    }), in: 1...100)
                    .tint(strip.light.colour.color)
                }
            }

            // Quick Colours (Hues + Warm White + Soft White)
            macCard {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Quick colours").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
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
                                            .strokeBorder(selected ? .white : .white.opacity(0.18), lineWidth: selected ? 2.2 : 0.75)
                                    }
                                    .shadow(color: selected ? swatch.rgb.color.opacity(0.6) : .clear, radius: 5)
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
                    Text("Modes").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(movie.presets.prefix(8)) { preset in
                            let active = !movie.isOn && strip.light.isOn && preset.look.matches(strip.light.look)
                            Button {
                                movie.applyFromMac { $0.apply(preset.look) }
                            } label: {
                                HStack(spacing: 7) {
                                    Circle()
                                        .fill(preset.look.colours[0].color)
                                        .frame(width: 10, height: 10)
                                    Image(systemName: preset.symbol).font(.caption)
                                    Text(preset.name).font(.subheadline.weight(.medium)).lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(active ? Color.white.opacity(0.18) : Color.white.opacity(0.06),
                                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(active ? .white.opacity(0.8) : .white.opacity(0.08), lineWidth: 1)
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
                    Text("Living light").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(AmbientScene.allCases) { scene in
                            let active = !movie.isOn && strip.light.isOn && strip.light.mode == .scene && strip.light.scene == scene
                            Button {
                                movie.applyFromMac { $0.setScene(scene) }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: scene.symbol)
                                        .foregroundStyle(scene.colours[0].color)
                                        .font(.caption.weight(.semibold))
                                    Text(scene.name).font(.caption.weight(.medium)).lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 7)
                                .background(active ? scene.colours[0].color.opacity(0.24) : Color.white.opacity(0.06),
                                            in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(active ? scene.colours[0].color : .white.opacity(0.08), lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Sleep Timer & Circadian
            macCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Sleep timer", systemImage: "moon.zzz.fill").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Spacer()
                        if strip.sleepTimerEndsAt != nil {
                            Button("Cancel") { strip.cancelSleepTimer() }
                                .buttonStyle(.borderless)
                                .font(.caption)
                                .foregroundStyle(Color.copper)
                        }
                    }
                    HStack(spacing: 8) {
                        ForEach([15, 30, 60], id: \.self) { mins in
                            Button("\(mins) min") {
                                movie.applyFromMac { $0.startSleepTimer(minutes: mins) }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    Divider().opacity(0.35)
                    let reading = CircadianLighting.reading()
                    Toggle(isOn: $triggers.circadianEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Follow the Sun").font(.subheadline.weight(.medium))
                            Text("\(reading.phase) · \(String(reading.kelvin))K · \(reading.brightness)%")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .tint(.copper)
                }
            }
        }
    }

    // MARK: Movie & Audio Tab

    private var movieTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            if movie.isScreenDark {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("The screen appears completely black. Some streaming apps and browsers block screen capture (DRM). Try Firefox, Chrome, or raise Dark floor below.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.9))
                }
                .padding(11)
                .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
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
                            .tint(.copper)
                    }
                    row("Intensity", value: "\(movie.intensity)%") {
                        Slider(value: Binding(get: { Double(movie.intensity) }, set: { movie.intensity = Int($0.rounded()) }), in: 0...100)
                            .tint(.copper)
                    }
                    row("Dark floor", value: movie.brightnessFloor == 0 ? "Off" : "\(movie.brightnessFloor)%") {
                        Slider(value: Binding(get: { Double(movie.brightnessFloor) }, set: { movie.brightnessFloor = Int($0.rounded()) }), in: 0...25)
                            .tint(.copper)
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

            macCard {
                Toggle(isOn: $movie.isAudioReactive) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("React to system audio", systemImage: "waveform")
                            .font(.subheadline.weight(.medium))
                        Text("Pulses softly with music and soundtracks using Screen & System Audio permission.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .tint(.copper)
            }
        }
    }

    // MARK: Desk & Setup Tab

    private var deskTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            macCard {
                VStack(alignment: .leading, spacing: 11) {
                    Text("Smart desk triggers").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    triggerToggle("Follow Mac sleep & wake",
                                  detail: "Turns lights off on sleep/lock and restores on wake.",
                                  isOn: $triggers.followMacSleep)
                    Divider().opacity(0.3)
                    triggerToggle("Auto Movie Mode for video",
                                  detail: "Starts automatically when IINA, VLC, Infuse, or TV goes fullscreen.",
                                  isOn: $triggers.autoMovieForVideoApps)
                    Divider().opacity(0.3)
                    triggerToggle("Video call fill light",
                                  detail: "Switches to flattering neutral light whenever your camera turns on.",
                                  isOn: $triggers.cameraFillLight)
                    Divider().opacity(0.3)
                    triggerToggle("Global shortcuts",
                                  detail: "⌃⌥⌘L toggles lights · ⌃⌥⌘M toggles Movie mode.",
                                  isOn: $triggers.hotkeysEnabled)
                }
            }

            if let next = movie.nextEvent {
                macCard {
                    HStack(spacing: 10) {
                        Image(systemName: "clock.fill").foregroundStyle(Color.copper)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Next automation").font(.caption).foregroundStyle(.secondary)
                            Text("\(next.look == nil ? "Lights off" : "Lights on") \(next.date.formatted(.relative(presentation: .named)))")
                                .font(.subheadline.weight(.medium))
                        }
                        Spacer()
                    }
                }
            }

            macCard {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Open at login (for Siri, relay & automations)",
                           isOn: Binding(get: { movie.opensAtLogin }, set: { movie.setOpensAtLogin($0) }))
                        .toggleStyle(.checkbox)
                    HStack {
                        if movie.hasApprovedPhone {
                            Button("Forget iPhone") { movie.forgetPhones() }
                                .controlSize(.small)
                        }
                        Spacer()
                        Button("Quit Lumi", action: quit)
                            .controlSize(.small)
                    }
                }
            }
        }
    }

    // MARK: Helpers

    private func macCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(.white.opacity(0.08), lineWidth: 0.75)
            }
    }

    private func triggerToggle(_ title: String, detail: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.medium))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.switch)
        .tint(.copper)
    }

    private func row(_ title: String, value: String? = nil, @ViewBuilder control: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                if let value {
                    Text(value).font(.caption.monospacedDigit().weight(.semibold))
                }
            }
            control().labelsHidden().frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

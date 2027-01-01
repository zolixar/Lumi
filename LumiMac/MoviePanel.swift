import SwiftUI

/// Whether the panel stays open while other apps are used, such as a video player.
@MainActor @Observable
final class PanelPin {
    var isOn = false
}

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
    @Bindable var pin: PanelPin
    var quit: () -> Void

    @State private var tab: Tab = .lights
    @State private var triggers = MacTriggers.shared
    @State private var quickColours = QuickColourStore.shared
    @State private var showsEffects = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                .background(ThinScroller())
            }
            .scrollIndicators(.automatic)
            // Shows that there is more below, on opening and when a part unfolds.
            .scrollIndicatorsFlash(onAppear: true)
            .scrollIndicatorsFlash(trigger: [tab.rawValue, "\(showsEffects)"])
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
            Button { pin.isOn.toggle() } label: {
                Image(systemName: pin.isOn ? "pin.fill" : "pin")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 28, height: 28)
                    .background(pin.isOn ? DS.Colors.selection : DS.Colors.tint, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .padding(.leading, 4)
            .help(pin.isOn ? "Close when you click elsewhere" : "Keep open while you use other apps")
            .accessibilityLabel("Keep panel open")
            .accessibilityAddTraits(pin.isOn ? [.isToggle, .isSelected] : .isToggle)
        }
        .textRole(.heading)
        .foregroundStyle(DS.Colors.ink)
        .padding(.horizontal, 14)
        .padding(.top, 10)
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

            if let endsAt = strip.sleepTimerEndsAt, endsAt > .now {
                TimelineView(Countdown.ticks(to: endsAt)) { context in
                    HStack(spacing: 8) {
                        GlassRingMedallion(progress: endsAt.timeIntervalSince(context.date) / max(strip.sleepTimerTotal, 1), valueText: "", label: "",
                                           color: DS.Colors.sigSleep, highlight: DS.Colors.sigAI, lineWidth: 4, showsValue: false)
                            .frame(width: 26, height: 26)
                            .accessibilityHidden(true)
                        Text("Fading off \(Countdown.text(to: endsAt, from: context.date))").monospacedDigit()
                        Spacer()
                        Button("Cancel") { strip.cancelSleepTimer() }
                            .buttonStyle(.plain)
                            .fontWeight(.semibold)
                    }
                    .textRole(.secondary, weight: .medium)
                    .foregroundStyle(DS.Colors.ink)
                    .wallChip()
                }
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
        .pictureTile(radius: DS.Radius.media)
        .padding(.horizontal, 12)
    }

    private var headerTitle: String {
        if movie.isOn { return movie.isAudioReactive ? "Movie + Music" : "Movie mode" }
        if !strip.light.isOn { return "Lights off" }
        return strip.light.look.name(in: movie.presets)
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
                VStack(spacing: 8) {
                    PercentSlider(
                        kind: .brightness,
                        value: Binding(get: { strip.light.brightness }, set: { level in
                            movie.applyFromMac(.brightness) { $0.setBrightness(level) }
                        }),
                        light: strip.light.isOn ? strip.light.look.colours[0].color : nil
                    )
                    if !movie.isOn, strip.light.isOn, strip.light.mode != .colour {
                        PercentSlider(
                            kind: .speed,
                            value: Binding(get: { strip.light.effectSpeed }, set: { speed in
                                movie.applyFromMac(.speed) { $0.setEffectSpeed(speed) }
                            })
                        )
                    }
                }
            }

            // Quick Colours (synced with iPhone Settings)
            macCard {
                VStack(alignment: .leading, spacing: 9) {
                    GroupLabel(title: "Quick colours")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 4), spacing: 7) {
                        ForEach(Array(quickColours.colours.enumerated()), id: \.offset) { _, rgb in
                            let name = Swatch.name(for: rgb)
                            Button {
                                movie.applyFromMac { $0.setColour(rgb, animated: true) }
                            } label: {
                                ColourCapsule(
                                    colour: rgb.color,
                                    isSelected: !movie.isOn && strip.light.isOn && strip.light.mode == .colour && strip.light.colour == rgb
                                )
                            }
                            .buttonStyle(PressStyle())
                            .help(name)
                            .accessibilityLabel(name)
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

            stripEffects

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
                        // A pinned panel stays open for hours.
                        TimelineView(.periodic(from: .now, by: 60)) { context in
                            let reading = CircadianLighting.reading(at: context.date)
                            triggerToggle("Follow the Sun",
                                          detail: "\(reading.phase) · \(String(reading.kelvin))K · \(reading.brightness)%",
                                          isOn: $triggers.circadianEnabled)
                        }
                    }
                }
            }
        }
    }

    /// The controller's own patterns. There are 22, so they stay folded away until wanted.
    private var stripEffects: some View {
        let playing = !movie.isOn && strip.light.isOn && strip.light.mode == .effect ? strip.light.effect : nil
        return macCard {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    withAnimation(reduceMotion ? DS.Motion.fade : DS.Motion.slide) { showsEffects.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        GroupLabel(title: "Strip effects")
                        Spacer()
                        if let playing {
                            Text(playing.shortName)
                                .textRole(.secondary)
                                .foregroundStyle(DS.Colors.inkMuted)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(DS.Colors.inkMuted)
                            .rotationEffect(.degrees(showsEffects ? 90 : 0))
                    }
                    .frame(minHeight: 24)
                    .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
                .accessibilityValue(showsEffects ? "Open" : "Closed")

                if showsEffects {
                    ForEach(StripEffect.Style.allCases, id: \.self) { style in
                        VStack(alignment: .leading, spacing: 7) {
                            Text(style.rawValue)
                                .textRole(.secondary, weight: .medium)
                                .foregroundStyle(DS.Colors.ink)
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                                ForEach(StripEffect.all.filter { $0.style == style }) { effect in
                                    Button { movie.applyFromMac { $0.setEffect(effect) } } label: {
                                        HStack(spacing: 7) {
                                            HStack(spacing: -5) {
                                                ForEach(Array(effect.colours.prefix(3).enumerated()), id: \.offset) { _, colour in
                                                    LightDot(colour: colour.color, size: 11)
                                                }
                                            }
                                            Text(effect.shortName).lineLimit(1).minimumScaleFactor(0.7)
                                        }
                                    }
                                    .buttonStyle(ChoiceButtonStyle(isChosen: playing == effect, fillsWidth: true))
                                    .accessibilityLabel(effect.name)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Movie & Audio Tab

    private var movieTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            if movie.isScreenDark {
                WarningNote(text: "The screen appears completely black. Some streaming apps and browsers block screen capture (DRM). Try Firefox, Chrome, or raise Dark scene floor below.")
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
                    VStack(spacing: 8) {
                        PercentSlider(kind: .brightness, value: $movie.brightness, light: movie.isOn ? movie.live.color : nil)
                        PercentSlider(kind: .intensity, value: $movie.intensity)
                        PercentSlider(kind: .floor, value: $movie.brightnessFloor)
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
                        LightDot(colour: next.look?.colours[0].color ?? DS.Wall.unlitLens, size: 14).frame(width: RowIcon.width)
                        VStack(alignment: .leading, spacing: 2) {
                            GroupLabel(title: "Next automation")
                            TimelineView(.periodic(from: .now, by: 60)) { context in
                                Text("\(next.look?.name(in: movie.presets) ?? "Lights off") \(Self.relative(next.date, to: context.date))")
                                    .textRole(.row)
                                    .monospacedDigit()
                                    .foregroundStyle(DS.Colors.ink)
                            }
                        }
                        Spacer()
                    }
                }
            }

            macCard {
                VStack(alignment: .leading, spacing: 10) {
                    triggerToggle("Open at login", detail: "Keeps Siri, Wi-Fi relay & schedules ready.",
                                  isOn: Binding(get: { movie.opensAtLogin }, set: { movie.setOpensAtLogin($0) }))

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

    /// "in 2 hours", counted from `now`.
    private static func relative(_ date: Date, to now: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        return formatter.localizedString(for: max(date, now), relativeTo: now)
    }

    private func macCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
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

/// Keeps the scroll bar over the cards. A mouse's wide one would push them out of line with the wall.
private struct ThinScroller: NSViewRepresentable {
    final class Finder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            thin()
        }

        func thin() { enclosingScrollView?.scrollerStyle = .overlay }
    }

    func makeNSView(context: Context) -> Finder { Finder() }
    func updateNSView(_ view: Finder, context: Context) { view.thin() }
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

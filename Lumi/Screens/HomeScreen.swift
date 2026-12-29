import SwiftUI

struct HomeScreen: View {
    @Binding var screen: RootView.Screen
    @State private var strip = StripController.shared
    @State private var mac = MacLink.shared
    @State private var presets = PresetStore.shared
    @State private var automations = AutomationStore.shared

    @State private var showsColours = false
    @State private var showsSleepSheet = false
    @State private var circadianOn = Lights.isCircadianEnabled
    @AppStorage(Lights.showFollowSunKey) private var showFollowSun = true
    @State private var wallDragStartBrightness: Int?
    @State private var wallDragHUD: Int?
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme

    private var light: LightState { strip.light }
    private var isConnected: Bool { strip.link == .connected }
    private var isRelaying: Bool { Lights.isRelayingViaMac }

    private var displayedLight: LightState {
        if mac.isMovieOn {
            return LightState(isOn: true, colour: mac.liveColour ?? RGB(70, 145, 255),
                              brightness: mac.movieSettings.brightness ?? 100)
        }
        return light
    }

    private var activeTint: Color {
        if mac.isMovieOn { return (mac.liveColour ?? RGB(90, 165, 255)).color }
        return light.isOn ? light.look.colours[0].color : DS.Colors.green
    }

    var body: some View {
        VStack(spacing: 0) {
            wall
            panel
        }
        .background(DS.Colors.ground.ignoresSafeArea())
        .sheet(isPresented: $showsColours) { ColourSheet() }
        .sheet(isPresented: $showsSleepSheet) { SleepTimerSheet() }
        .onAppear { circadianOn = Lights.isCircadianEnabled }
    }

    // MARK: Always-Dark Wall Hero Card (radius 28, inset cleanly below status bar for Light & Dark legibility)

    private var wall: some View {
        let heroShape = RoundedRectangle(cornerRadius: DS.Radius.heroCard, style: .continuous)

        return ZStack {
            VStack(spacing: 0) {
                Spacer(minLength: 56)
                HStack(alignment: .bottom, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        statusBadges
                        Text(headline)
                            .font(DS.Font.hero(38))
                            .tracking(-1.1)
                            .lineSpacing(-3)
                            .lineLimit(2)
                            .minimumScaleFactor(0.62)
                            .contentTransition(.opacity)
                            .accessibilityAddTraits(.isHeader)
                        Text(detail)
                            .font(.system(size: 13.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(Color.white.opacity(0.78))
                            .fixedSize(horizontal: false, vertical: true)
                        if let action {
                            action
                                .padding(.top, 6)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if (isConnected || isRelaying), !mac.isMovieOn, !mac.isWorking {
                        RockerSwitch(
                            isOn: Binding(get: { light.isOn }, set: { Lights.setPower($0) }),
                            glowColour: activeTint
                        )
                    }
                }
                .shadow(color: .black.opacity(0.32), radius: 6)
            }
            .foregroundStyle(.white)
            .tint(.white)
            .padding(.horizontal, 18)
            .padding(.bottom, 18)

            // Floating HUD pill while dragging vertically on the plaster wall to dim.
            if let hud = wallDragHUD {
                HStack(spacing: 8) {
                    Image(systemName: "sun.max.fill")
                        .foregroundStyle(DS.Colors.gold)
                    Text("\(hud)%")
                        .font(DS.Font.metric(20))
                        .contentTransition(.numericText())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Color(hex: 0x1F1F23, opacity: 0.88), in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1) }
                .shadow(color: .black.opacity(0.45), radius: 14, y: 4)
                .transition(.scale(scale: 0.88).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            WallView(light: displayedLight, isLive: isConnected || mac.isMovieOn || isRelaying, tapeY: 28)
        }
        .clipShape(heroShape)
        .liquidGlassRim(radius: DS.Radius.heroCard, intensity: scheme == .dark ? 0.85 : 0.65)
        .shadow(
            color: scheme == .dark ? .black.opacity(0.42) : Color(hex: 0x14161C, opacity: 0.14),
            radius: scheme == .dark ? 20 : 18,
            y: 8
        )
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .contentShape(heroShape)
        .onTapGesture(count: 2) {
            guard Lights.canChange, !mac.isMovieOn else { return }
            Lights.setPower(!light.isOn)
        }
        .gesture(
            DragGesture(minimumDistance: 16)
                .onChanged { drag in
                    guard Lights.canChange else { return }
                    guard abs(drag.translation.height) > abs(drag.translation.width) else { return }
                    if wallDragStartBrightness == nil {
                        wallDragStartBrightness = mac.isMovieOn ? (mac.movieSettings.brightness ?? 100) : light.brightness
                    }
                    let base = wallDragStartBrightness ?? 50
                    let delta = Int((-drag.translation.height / 2.2).rounded())
                    let next = min(max(base + delta, 1), 100)
                    wallDragHUD = next
                    if mac.isMovieOn {
                        if next != mac.movieSettings.brightness {
                            mac.updateMovieSettings(.init(brightness: next))
                        }
                    } else if next != light.brightness {
                        Lights.setBrightness(next)
                    }
                }
                .onEnded { _ in
                    wallDragStartBrightness = nil
                    withAnimation(DS.Motion.micro) { wallDragHUD = nil }
                }
        )
        .animation(DS.Motion.standard, value: wallDragHUD != nil)
    }

    @ViewBuilder
    private var statusBadges: some View {
        HStack(spacing: 8) {
            if mac.isMovieOn {
                wallPillBadge(text: mac.isAudioReactive ? "Movie + Music" : "Live on Mac",
                              colour: DS.Colors.cyan)
            } else if isRelaying {
                wallPillBadge(text: "Via your Mac", colour: DS.Colors.cyan)
            } else if isConnected {
                wallPillBadge(text: strip.connectedStripName ?? "ELK-BLEDOM", colour: DS.Colors.green)
            } else if strip.link == .searching {
                wallPillBadge(text: "Searching", colour: DS.Colors.amber)
            } else {
                wallPillBadge(text: "Offline", colour: DS.Colors.red)
            }

            if let endsAt = Lights.activeSleepTimerEndsAt {
                Button { showsSleepSheet = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(DS.Colors.amber)
                        Text(endsAt, style: .timer)
                            .font(DS.Font.rowMetric(11.5))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(Color(hex: 0x151517, opacity: 0.72), in: Capsule())
                    .overlay { Capsule().strokeBorder(DS.Colors.amber.opacity(0.55), lineWidth: 1) }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func wallPillBadge(text: String, colour: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(colour)
                .frame(width: 6.5, height: 6.5)
                .shadow(color: colour.opacity(0.85), radius: 3)
            Text(text)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.95))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4.5)
        .background(Color(hex: 0x151517, opacity: 0.65), in: Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1) }
    }

    private var headline: String {
        if mac.isMovieOn { return mac.isAudioReactive ? "Movie + Music" : "Movie mode" }
        if mac.isWorking { return mac.isWaitingForApproval ? "Click Allow on your Mac" : "Looking for your Mac" }
        if isRelaying { return !light.isOn ? "Off" : current?.name ?? light.look.name }
        return switch strip.link {
        case .connected: !light.isOn ? "Off" : current?.name ?? light.look.name
        case .searching: "Looking for your strip"
        case .notFound: "Can’t find your strip"
        case .disconnected: strip.isHeldByAnotherApp ? "Strip still in use" : "Disconnected"
        case .bluetoothOff: "Bluetooth is off"
        case .notAllowed: "Bluetooth isn’t allowed"
        }
    }

    private var detail: String {
        if mac.isMovieOn {
            if mac.isWorking { return "Ending…" }
            if mac.isScreenDark { return "Screen looks dark — some streaming apps block capture." }
            return "Drag the wall to dim, or tune Movie mode below."
        }
        if mac.isWorking { return mac.isWaitingForApproval ? "It’s asking if this iPhone can control your lights." : "This takes a few seconds." }
        if isRelaying {
            return !light.isOn ? "Out of Bluetooth range — relaying through your Mac."
                : "\(light.brightness)% brightness · relayed through your Mac"
        }
        return switch strip.link {
        case .connected:
            !light.isOn ? "Double-tap the wall or pick a colour"
                : light.mode == .effect || light.mode == .scene
                    ? "\(light.brightness)% brightness · speed \(light.effectSpeed)"
                    : "\(light.brightness)% brightness · drag wall to dim"
        case .searching: "Keep your iPhone near it."
        case .notFound: "Check that it’s plugged in and nearby, and close duoCo Strip if it’s open."
        case .disconnected:
            strip.isHeldByAnotherApp
                ? "Another app on this iPhone is still connected to it. Close nRF Connect or duoCo Strip to free it."
                : "Your Mac and other devices can use the strip now."
        case .bluetoothOff: "Turn it on in Control Centre or Settings."
        case .notAllowed: "Lumi needs Bluetooth to reach the strip. Allow it in Settings."
        }
    }

    private var action: AnyView? {
        if mac.isMovieOn {
            return AnyView(
                Button {
                    mac.attempt { try await mac.stopMovie() }
                } label: {
                    Text("End movie mode")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.Colors.inkLight)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.white, in: Capsule())
                }
                .buttonStyle(PressStyle())
                .disabled(mac.isWorking)
            )
        }
        if isRelaying { return nil }
        return switch strip.link {
        case .notFound:
            AnyView(wallHeroActionButton("Search again") { strip.search(rescan: true) })
        case .disconnected:
            AnyView(wallHeroActionButton("Connect") { strip.start() })
        case .notAllowed:
            AnyView(wallHeroActionButton("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            })
        default: nil
        }
    }

    private func wallHeroActionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(DS.Colors.green, in: Capsule())
        }
        .buttonStyle(PressStyle())
    }

    private var current: Preset? {
        light.isOn ? presets.presets.first { $0.look.matches(light.look) } : nil
    }

    // MARK: Lower Panel

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if mac.isMovieOn {
                movieDeck
            } else {
                standardDeck
            }
        }
        .padding(.top, 14)
        .padding(.bottom, 12)
        .background(DS.Colors.ground)
    }

    // MARK: Couch-Side Movie Mode Live Control Deck

    private var movieDeck: some View {
        VStack(alignment: .leading, spacing: 12) {
            if mac.isScreenDark {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(DS.Colors.amber)
                    Text("Streaming DRM may be blocking capture. Try raising Dark scene floor or switch browser.")
                        .font(.caption)
                        .foregroundStyle(DS.Colors.ink)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DS.Colors.amberTint, in: RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                        .strokeBorder(DS.Colors.amber.opacity(0.35), lineWidth: 1)
                }
                .padding(.horizontal, 16)
            }

            VStack(spacing: 10) {
                PercentSlider(
                    kind: .brightness,
                    value: Binding(
                        get: { mac.movieSettings.brightness ?? 100 },
                        set: { mac.updateMovieSettings(.init(brightness: $0)) }
                    ),
                    tint: activeTint
                )
                PercentSlider(
                    kind: .intensity,
                    value: Binding(
                        get: { mac.movieSettings.intensity ?? 55 },
                        set: { mac.updateMovieSettings(.init(intensity: $0)) }
                    ),
                    tint: DS.Colors.blue
                )
                PercentSlider(
                    kind: .floor,
                    value: Binding(
                        get: { mac.movieSettings.brightnessFloor ?? 6 },
                        set: { mac.updateMovieSettings(.init(brightnessFloor: $0)) }
                    ),
                    tint: Swatch.warmWhite.rgb.color
                )
            }
            .padding(14)
            .topLitCard(radius: DS.Radius.card)
            .padding(.horizontal, 16)

            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    DSPillSegmentedControl(
                        options: [
                            .init(value: MovieSettingsPayload.Reaction.gentle, title: "Gentle"),
                            .init(value: MovieSettingsPayload.Reaction.adaptive, title: "Adaptive"),
                            .init(value: MovieSettingsPayload.Reaction.quick, title: "Quick"),
                        ],
                        selection: Binding(
                            get: { mac.movieSettings.reaction ?? .adaptive },
                            set: { mac.updateMovieSettings(.init(reaction: $0)) }
                        ),
                        compact: true
                    )

                    DSPillSegmentedControl(
                        options: [
                            .init(value: MovieSettingsPayload.SamplingZone.edges, title: "Edges"),
                            .init(value: MovieSettingsPayload.SamplingZone.fullFrame, title: "Whole"),
                        ],
                        selection: Binding(
                            get: { mac.movieSettings.samplingZone ?? .edges },
                            set: { mac.updateMovieSettings(.init(samplingZone: $0)) }
                        ),
                        compact: true
                    )
                    .frame(width: 132)
                }

                HStack(spacing: 10) {
                    TintedIconTile(systemName: "waveform", color: DS.Colors.cyan, size: 30, iconSize: 14, cornerRadius: 9)
                    Toggle(isOn: Binding(
                        get: { mac.isAudioReactive },
                        set: { mac.updateMovieSettings(.init(isAudioReactive: $0)) }
                    )) {
                        Text("React to Mac audio")
                            .font(DS.Font.rowLabel(14))
                            .foregroundStyle(DS.Colors.ink)
                    }
                    .tint(DS.Colors.iosGreen)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .topLitCard(radius: 18, highlighted: mac.isAudioReactive)
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: Standard Desk & Room Controls

    private var standardDeck: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Primary Light Control Card (concentric 24pt card -> 14pt sliders & 9pt LED tiles)
            VStack(spacing: 12) {
                colours.fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 8) {
                    PercentSlider(
                        kind: .brightness,
                        value: Binding(get: { light.brightness }, set: { Lights.setBrightness($0) }),
                        tint: activeTint
                    )
                    if light.mode == .effect || light.mode == .scene {
                        PercentSlider(
                            kind: .speed,
                            value: Binding(get: { light.effectSpeed }, set: { Lights.setEffectSpeed($0) }),
                            tint: DS.Colors.indigo
                        )
                    }
                }
                .disabled(!Lights.canChange)
                .opacity(Lights.canChange ? 1 : 0.62)
            }
            .padding(14)
            .topLitCard(radius: DS.Radius.card)
            .padding(.horizontal, 16)

            quickActions.padding(.horizontal, 16)
            modes
            nextAutomation.padding(.horizontal, 16)
        }
    }

    /// 7 vivid hues + Warm White for instant monitor bias lighting + `...` More Colours.
    private var quickSwatches: [Swatch] {
        [
            Swatch.hues[0], Swatch.hues[1], Swatch.hues[2], Swatch.hues[3],
            Swatch.hues[4], Swatch.hues[5], Swatch.hues[6], Swatch.warmWhite,
        ]
    }

    private var colours: some View {
        HStack(spacing: 7) {
            ForEach(quickSwatches) { swatch in
                Button { Lights.setColour(swatch.rgb, animated: true) } label: {
                    LEDChip(
                        colour: swatch.rgb.color,
                        isSelected: (isConnected || isRelaying) && light.isOn && light.mode == .colour && light.colour == swatch.rgb
                    )
                    .aspectRatio(1, contentMode: .fit)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(swatch.name)
            }
            Button { showsColours = true } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(DS.Colors.inkMuted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DS.Colors.well, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(DS.Colors.hair, lineWidth: 1)
                    }
                    .aspectRatio(1, contentMode: .fit)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("More colours and white warmth")
        }
        .disabled(!Lights.canChange)
        .opacity(Lights.canChange ? 1 : 0.58)
    }

    private var quickActions: some View {
        let sun = CircadianLighting.reading()
        let sleepActive = Lights.activeSleepTimerEndsAt != nil
        return HStack(spacing: 10) {
            Button { showsSleepSheet = true } label: {
                HStack(spacing: 9) {
                    TintedIconTile(
                        systemName: "moon.zzz.fill",
                        color: sleepActive ? DS.Colors.amber : DS.Colors.purple,
                        size: 28,
                        iconSize: 13,
                        cornerRadius: 8
                    )
                    if let end = Lights.activeSleepTimerEndsAt {
                        Text(end, style: .timer)
                            .font(DS.Font.rowMetric(13.5))
                            .foregroundStyle(DS.Colors.amberText)
                    } else {
                        Text("Sleep timer")
                            .font(DS.Font.rowLabel(13.5))
                            .foregroundStyle(DS.Colors.ink)
                    }
                    Spacer(minLength: 0)
                    if !showFollowSun {
                        if !sleepActive {
                            Text("Gentle fade")
                                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                                .foregroundStyle(DS.Colors.inkFaint)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DS.Colors.inkFaint)
                    }
                }
                .padding(.horizontal, showFollowSun ? 11 : 14)
                .padding(.vertical, 9)
                .topLitCard(radius: 16, accent: sleepActive ? DS.Colors.amber : nil)
            }
            .buttonStyle(PressStyle())
            .disabled(!Lights.canChange)

            if showFollowSun {
                Button {
                    withAnimation(DS.Motion.standard) {
                        circadianOn.toggle()
                        Lights.isCircadianEnabled = circadianOn
                    }
                } label: {
                    HStack(spacing: 9) {
                        TintedIconTile(
                            systemName: "sun.horizon.fill",
                            color: circadianOn ? DS.Colors.green : DS.Colors.amber,
                            size: 28,
                            iconSize: 13,
                            cornerRadius: 8
                        )
                        Text(circadianOn ? "\(String(sun.kelvin))K Sun" : "Follow Sun")
                            .font(DS.Font.rowMetric(13.5))
                            .foregroundStyle(circadianOn ? DS.Colors.greenLift : DS.Colors.ink)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .topLitCard(radius: 16, highlighted: circadianOn)
                }
                .buttonStyle(PressStyle())
                .disabled(!Lights.canChange)
            }
        }
    }

    private var modes: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                MovieTile(ledCount: 4, cornerRadius: DS.Radius.well)
                    .frame(width: 160, height: 96)
                ForEach(presets.presets) { preset in
                    PresetTile(preset: preset, cornerRadius: DS.Radius.well)
                        .frame(width: 130, height: 96)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 3)
        }
        .scrollIndicators(.hidden)
    }

    private var nextAutomation: some View {
        let upcoming = automations.automations.nextEvent(after: .now)
        return HStack(spacing: 9) {
            Button { screen = .automations } label: {
                HStack(spacing: 11) {
                    if let look = upcoming?.look {
                        Circle()
                            .fill(look.colours[0].color)
                            .frame(width: 10, height: 10)
                            .shadow(color: look.colours[0].color.opacity(0.65), radius: 4)
                    } else {
                        TintedIconTile(systemName: "clock.fill", color: DS.Colors.indigo, size: 26, iconSize: 12, cornerRadius: 8)
                    }
                    Text(nextText(upcoming))
                        .font(DS.Font.rowMetric(13.5))
                        .foregroundStyle(DS.Colors.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DS.Colors.inkFaint)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 46)
                .topLitCard(radius: 16)
            }
            .buttonStyle(PressStyle())

            if let upcoming {
                Button {
                    automations.skipNext(for: upcoming.automation)
                    WidgetBridge.publish()
                } label: {
                    Text("Skip")
                        .font(DS.Font.rowLabel(13.5))
                        .foregroundStyle(DS.Colors.ink)
                        .padding(.horizontal, 15)
                        .frame(minHeight: 46)
                        .background(DS.Colors.well, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(DS.Colors.hair, lineWidth: 1)
                        }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Skip next automation")
            }
        }
    }

    private func nextText(_ next: Automation.Event?) -> String {
        guard let next else { return "Set times for your lights" }
        let time = next.date.formatted(date: .omitted, time: .shortened)
        let what = next.look.map { "\($0.name) at \(time)" } ?? "Off at \(time)"
        if Calendar.current.isDateInToday(next.date) { return what }
        return "\(what), \(Calendar.current.isDateInTomorrow(next.date) ? "tomorrow" : next.date.formatted(.dateTime.weekday(.wide)))"
    }
}

/// Every colour, white warmth Kelvin slider, properly wired brightness, exact picker, and Save as Mode.
private struct ColourSheet: View {
    @State private var strip = StripController.shared
    @State private var kelvin: Double = 3200
    @State private var savingPreset: Preset?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.self) private var environment

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ColourGrid(selection: strip.light.isOn && strip.light.mode == .colour ? strip.light.colour : nil) { colour in
                        Lights.setColour(colour, animated: false)
                    }
                    .panel()

                    VStack(spacing: 16) {
                        KelvinSlider(kelvin: $kelvin) { rgb in
                            Lights.setColour(rgb, animated: false)
                        }
                        PercentSlider(
                            kind: .brightness,
                            value: Binding(get: { strip.light.brightness }, set: { Lights.setBrightness($0) }),
                            tint: strip.light.colour.color
                        )
                    }
                    .panel()

                    HStack {
                        TintedIconTile(systemName: "eyedropper", color: DS.Colors.pink, size: 30, iconSize: 14, cornerRadius: 9)
                        ColorPicker("Exact colour", selection: Binding(
                            get: { strip.light.colour.color },
                            set: { colour in Lights.setColour(RGB(colour, in: environment), animated: false) }
                        ), supportsOpacity: false)
                        .font(DS.Font.rowLabel(14.5))
                        .foregroundStyle(DS.Colors.ink)
                    }
                    .padding(14)
                    .topLitCard(radius: 18)

                    Button {
                        savingPreset = Preset(name: "", symbol: Preset.symbols[0], look: strip.light.look)
                    } label: {
                        Label("Save current light as a mode", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(DSPrimaryButtonStyle())
                }
                .padding(20)
                .disabled(!Lights.canChange)
                .opacity(Lights.canChange ? 1 : 0.45)
            }
            .background(DS.Colors.ground.ignoresSafeArea())
            .navigationTitle("Colours & Warmth")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(item: $savingPreset) { PresetEditor(preset: $0, isNew: true) }
        }
        .presentationDetents([.height(580), .large])
    }
}

/// Tactile Sleep Timer bottom sheet with gentle fade-off presets.
private struct SleepTimerSheet: View {
    @State private var customMinutes = 20
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let endsAt = Lights.activeSleepTimerEndsAt {
                    VStack(spacing: 10) {
                        TintedIconTile(systemName: "moon.zzz.fill", color: DS.Colors.amber, size: 46, iconSize: 22, cornerRadius: 14)
                        Text(endsAt, style: .timer)
                            .font(DS.Font.metric(44))
                            .tracking(-1.0)
                            .foregroundStyle(DS.Colors.ink)
                        Text("Brightness dims gently over the final 2 minutes before switching off.")
                            .font(.subheadline)
                            .foregroundStyle(DS.Colors.inkMuted)
                            .multilineTextAlignment(.center)
                        Button("Cancel sleep timer", role: .destructive) {
                            Lights.cancelSleepTimer()
                            dismiss()
                        }
                        .buttonStyle(DSDestructiveButtonStyle())
                        .padding(.top, 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .topLitCard(radius: DS.Radius.card, accent: DS.Colors.amber)
                } else {
                    Text("Lights dim gently over the final 2 minutes before switching off.")
                        .font(.subheadline)
                        .foregroundStyle(DS.Colors.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach([15, 30, 45, 60], id: \.self) { mins in
                            Button {
                                Lights.startSleepTimer(minutes: mins)
                                dismiss()
                            } label: {
                                VStack(spacing: 3) {
                                    Text("\(mins)")
                                        .font(DS.Font.metric(30))
                                        .foregroundStyle(DS.Colors.ink)
                                    Text("minutes")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(DS.Colors.inkFaint)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .topLitCard(radius: DS.Radius.well)
                            }
                            .buttonStyle(PressStyle())
                        }
                    }

                    HStack(spacing: 12) {
                        Stepper(value: $customMinutes, in: 1...180, step: 5) {
                            HStack(spacing: 6) {
                                Text("Custom")
                                    .font(DS.Font.rowLabel(14))
                                    .foregroundStyle(DS.Colors.inkMuted)
                                Text("\(customMinutes) min")
                                    .font(DS.Font.rowMetric(14.5))
                                    .foregroundStyle(DS.Colors.ink)
                            }
                        }
                        Button("Start") {
                            Lights.startSleepTimer(minutes: customMinutes)
                            dismiss()
                        }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(DS.Colors.green, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .buttonStyle(PressStyle())
                    }
                    .padding(14)
                    .topLitCard(radius: DS.Radius.well)
                }

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(DS.Colors.ground.ignoresSafeArea())
            .navigationTitle("Sleep timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.height(390)])
    }
}

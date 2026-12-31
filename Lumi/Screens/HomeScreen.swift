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
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var tileHeight: CGFloat = 96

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

    /// The colour of the brightness slider: the light itself, or grey while it is off.
    private var lightColour: Color? {
        if mac.isMovieOn { return (mac.liveColour ?? RGB(90, 165, 255)).color }
        return light.isOn ? light.look.colours[0].color : nil
    }

    var body: some View {
        // One fixed page, with the wall filling what is left. It only scrolls when large text needs more room.
        ViewThatFits(in: .vertical) {
            page
            ScrollView { page }
        }
        .background(DS.Colors.canvas.ignoresSafeArea())
        .sheet(isPresented: $showsColours) { ColourSheet() }
        .sheet(isPresented: $showsSleepSheet) { SleepTimerSheet() }
        .onAppear { circadianOn = Lights.isCircadianEnabled }
    }

    private var page: some View {
        VStack(spacing: 0) {
            wall
            panel
        }
    }

    // MARK: The Wall

    private var wall: some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.window, style: .continuous)

        return ZStack {
            VStack(spacing: 0) {
                Spacer(minLength: 56)
                HStack(alignment: .bottom, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        statusBadges
                        Text(headline)
                            .textRole(.hero)
                            .foregroundStyle(DS.Colors.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.62)
                            .contentTransition(.opacity)
                            .accessibilityAddTraits(.isHeader)
                        Text(detail)
                            .textRole(.caption)
                            .monospacedDigit()
                            .foregroundStyle(DS.Colors.inkMutedOnGlass)
                            .fixedSize(horizontal: false, vertical: true)
                        if let action {
                            action
                                .padding(.top, 6)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if (isConnected || isRelaying), !mac.isMovieOn, !mac.isWorking {
                        RockerSwitch(isOn: Binding(get: { light.isOn }, set: { Lights.setPower($0) }))
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)

            // The new brightness, while a finger drags up or down the wall.
            if let hud = wallDragHUD {
                HStack(spacing: 8) {
                    Image(systemName: "sun.max.fill")
                    Text("\(hud)%")
                }
                .textRole(.title)
                .monospacedDigit()
                .foregroundStyle(DS.Colors.ink)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .glass(in: Capsule())
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            WallView(light: displayedLight, isLive: isConnected || mac.isMovieOn || isRelaying, tapeY: 28)
        }
        .onLitWall()
        .pictureTile(radius: DS.Radius.window)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .contentShape(shape)
        .onTapGesture(count: 2) {
            guard Lights.canChange, !mac.isMovieOn else { return }
            Lights.setPower(!light.isOn)
        }
        // Before the page's own scrolling, so the wall dims at every text size.
        .highPriorityGesture(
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
                    wallDragHUD = nil
                }
        )
        .animation(DS.Motion.fade, value: wallDragHUD != nil)
    }

    private var statusBadges: some View {
        HStack(spacing: 8) {
            if mac.isMovieOn {
                wallStatus(mac.isAudioReactive ? "Movie + Music" : "Live on Mac", isActive: true)
            } else if isRelaying {
                wallStatus("Via your Mac", isActive: true)
            } else if isConnected {
                wallStatus(strip.connectedStripName ?? "ELK-BLEDOM", isActive: true)
            } else {
                wallStatus(strip.link == .searching ? "Searching" : "Offline", isActive: false)
            }

            if let endsAt = Lights.activeSleepTimerEndsAt {
                Button { showsSleepSheet = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "moon.zzz.fill")
                        Text(endsAt, style: .timer).monospacedDigit()
                    }
                    .textRole(.caption, weight: .semibold)
                    .foregroundStyle(DS.Colors.ink)
                    .wallChip()
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private func wallStatus(_ text: String, isActive: Bool) -> some View {
        HStack(spacing: 4) {
            StatusDot(isActive: isActive)
            Text(text)
        }
        .textRole(.caption, weight: .semibold)
        .foregroundStyle(DS.Colors.ink)
        .wallChip()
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
                }
                .buttonStyle(PrimaryButtonStyle(size: .compact))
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
        Button(title, action: action).buttonStyle(PrimaryButtonStyle(size: .compact))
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
    }

    /// Side by side, or below each other once the text is too large for that.
    private func pair(@ViewBuilder _ content: () -> some View) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout(content)
    }

    // MARK: Movie Mode

    private var movieDeck: some View {
        VStack(alignment: .leading, spacing: 12) {
            if mac.isScreenDark {
                WarningNote(text: "Streaming DRM may be blocking capture. Try raising Dark scene floor or switch browser.")
                    .padding(.horizontal, 16)
            }

            VStack(spacing: 10) {
                PercentSlider(
                    kind: .brightness,
                    value: Binding(
                        get: { mac.movieSettings.brightness ?? 100 },
                        set: { mac.updateMovieSettings(.init(brightness: $0)) }
                    ),
                    light: lightColour
                )
                PercentSlider(
                    kind: .intensity,
                    value: Binding(
                        get: { mac.movieSettings.intensity ?? 55 },
                        set: { mac.updateMovieSettings(.init(intensity: $0)) }
                    )
                )
                PercentSlider(
                    kind: .floor,
                    value: Binding(
                        get: { mac.movieSettings.brightnessFloor ?? 6 },
                        set: { mac.updateMovieSettings(.init(brightnessFloor: $0)) }
                    )
                )
            }
            .padding(14)
            .paperCard(radius: DS.Radius.panel)
            .padding(.horizontal, 16)

            VStack(spacing: 10) {
                pair {
                    SegmentedControl(
                        options: [
                            .init(value: MovieSettingsPayload.Reaction.gentle, title: "Gentle"),
                            .init(value: MovieSettingsPayload.Reaction.adaptive, title: "Adaptive"),
                            .init(value: MovieSettingsPayload.Reaction.quick, title: "Quick"),
                        ],
                        selection: Binding(
                            get: { mac.movieSettings.reaction ?? .adaptive },
                            set: { mac.updateMovieSettings(.init(reaction: $0)) }
                        )
                    )

                    SegmentedControl(
                        options: [
                            .init(value: MovieSettingsPayload.SamplingZone.edges, title: "Edges"),
                            .init(value: MovieSettingsPayload.SamplingZone.fullFrame, title: "Whole"),
                        ],
                        selection: Binding(
                            get: { mac.movieSettings.samplingZone ?? .edges },
                            set: { mac.updateMovieSettings(.init(samplingZone: $0)) }
                        )
                    )
                    .frame(width: typeSize.isAccessibilitySize ? nil : 132)
                }

                HStack(spacing: 10) {
                    RowIcon(systemName: "waveform")
                    Toggle(isOn: Binding(
                        get: { mac.isAudioReactive },
                        set: { mac.updateMovieSettings(.init(isAudioReactive: $0)) }
                    )) {
                        Text("React to Mac audio")
                            .textRole(.row)
                            .foregroundStyle(DS.Colors.ink)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .paperCard()
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: Lights

    private var standardDeck: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 12) {
                colours.fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 8) {
                    PercentSlider(
                        kind: .brightness,
                        value: Binding(get: { light.brightness }, set: { Lights.setBrightness($0) }),
                        light: lightColour
                    )
                    if light.mode == .effect || light.mode == .scene {
                        PercentSlider(
                            kind: .speed,
                            value: Binding(get: { light.effectSpeed }, set: { Lights.setEffectSpeed($0) })
                        )
                    }
                }
                .disabled(!Lights.canChange)
                .opacity(Lights.canChange ? 1 : 0.6)
            }
            .padding(14)
            .paperCard(radius: DS.Radius.panel)
            .padding(.horizontal, 16)

            quickActions.padding(.horizontal, 16)
            modes
            nextAutomation.padding(.horizontal, 16)
        }
    }

    /// 7 vivid hues + White + `...` More Colours, which has the warm whites.
    private var quickSwatches: [Swatch] {
        [
            Swatch.hues[0], Swatch.hues[1], Swatch.hues[2], Swatch.hues[3],
            Swatch.hues[4], Swatch.hues[5], Swatch.hues[6], Swatch.white,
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
                    .contentShape(Rectangle().inset(by: -7))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(swatch.name)
            }
            Button { showsColours = true } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DS.Colors.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DS.Colors.tint, in: Circle())
                    .aspectRatio(1, contentMode: .fit)
                    .contentShape(Rectangle().inset(by: -7))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("More colours and white warmth")
        }
        .disabled(!Lights.canChange)
        .opacity(Lights.canChange ? 1 : 0.6)
    }

    private var quickActions: some View {
        let sun = CircadianLighting.reading()
        let sleepActive = Lights.activeSleepTimerEndsAt != nil
        return pair {
            Button { showsSleepSheet = true } label: {
                HStack(spacing: 8) {
                    RowIcon(systemName: "moon.zzz.fill")
                    if let end = Lights.activeSleepTimerEndsAt {
                        Text(end, style: .timer).monospacedDigit()
                    } else {
                        Text("Sleep timer")
                    }
                    Spacer(minLength: 0)
                    if !showFollowSun {
                        if !sleepActive {
                            Text("Gentle fade").foregroundStyle(DS.Colors.inkMuted)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(DS.Colors.inkMuted)
                    }
                }
                .quickCard(isOn: sleepActive)
            }
            .buttonStyle(PressStyle())
            .disabled(!Lights.canChange)

            if showFollowSun {
                Button {
                    circadianOn.toggle()
                    Lights.isCircadianEnabled = circadianOn
                } label: {
                    HStack(spacing: 8) {
                        RowIcon(systemName: "sun.horizon.fill")
                        Text(circadianOn ? "\(String(sun.kelvin))K Sun" : "Follow Sun")
                            .monospacedDigit()
                        Spacer(minLength: 0)
                    }
                    .quickCard(isOn: circadianOn)
                }
                .buttonStyle(PressStyle())
                .disabled(!Lights.canChange)
                .accessibilityAddTraits(circadianOn ? .isSelected : [])
            }
        }
    }

    private var modes: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                MovieTile(ledCount: 4)
                    .frame(width: tileHeight * 1.67, height: tileHeight)
                ForEach(presets.presets) { preset in
                    PresetTile(preset: preset)
                        .frame(width: tileHeight * 1.35, height: tileHeight)
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
    }

    private var nextAutomation: some View {
        let upcoming = automations.automations.nextEvent(after: .now)
        return pair {
            Button { screen = .automations } label: {
                HStack(spacing: 11) {
                    if let look = upcoming?.look {
                        LightDot(colour: look.colours[0].color)
                    } else {
                        RowIcon(systemName: "clock.fill")
                    }
                    Text(nextText(upcoming))
                        .textRole(.secondary, weight: .medium)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(0.85)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundStyle(DS.Colors.inkMuted)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .frame(minHeight: 46)
                .paperCard()
            }
            .buttonStyle(PressStyle())

            if let upcoming {
                Button {
                    automations.skipNext(for: upcoming.automation)
                    WidgetBridge.publish()
                } label: {
                    Text("Skip").textRole(.secondary, weight: .semibold)
                }
                .buttonStyle(SecondaryButtonStyle(fillsWidth: typeSize.isAccessibilitySize))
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

private extension View {
    /// One of the two cards under the brightness. A running one has a ring.
    func quickCard(isOn: Bool) -> some View {
        textRole(.secondary, weight: .medium)
            .foregroundStyle(DS.Colors.ink)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minHeight: 46)
            .paperCard()
            .overlay {
                RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                    .strokeBorder(DS.Colors.signal, lineWidth: 2.5)
                    .opacity(isOn ? 1 : 0)
            }
            .motion(DS.Motion.press, value: isOn)
    }
}

/// Every colour, white warmth, brightness, an exact picker, and Save as Mode.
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
                            light: strip.light.colour.color
                        )
                    }
                    .panel()

                    HStack {
                        RowIcon(systemName: "eyedropper")
                        ColorPicker("Exact colour", selection: Binding(
                            get: { strip.light.colour.color },
                            set: { colour in Lights.setColour(RGB(colour, in: environment), animated: false) }
                        ), supportsOpacity: false)
                        .textRole(.row)
                        .foregroundStyle(DS.Colors.ink)
                    }
                    .padding(14)
                    .paperCard(radius: DS.Radius.panel)

                    Button {
                        savingPreset = Preset(name: "", symbol: Preset.symbols[0], look: strip.light.look)
                    } label: {
                        Label("Save current light as a mode", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
                }
                .padding(20)
                .disabled(!Lights.canChange)
                .opacity(Lights.canChange ? 1 : 0.6)
            }
            .onCanvas()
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

/// Turns the lights off after a while, with a gentle fade.
private struct SleepTimerSheet: View {
    @State private var customMinutes = 20
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let endsAt = Lights.activeSleepTimerEndsAt {
                        running(until: endsAt)
                    } else {
                        choices
                    }
                }
                .padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onCanvas()
            .navigationTitle("Sleep timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(410)])
    }

    private func running(until endsAt: Date) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(.title, weight: .medium))
                .foregroundStyle(DS.Colors.ink)
                .accessibilityHidden(true)
            Text(endsAt, style: .timer)
                .textRole(.hero)
                .monospacedDigit()
                .foregroundStyle(DS.Colors.ink)
            Text("Brightness dims gently over the final 2 minutes before switching off.")
                .textRole(.secondary)
                .foregroundStyle(DS.Colors.inkMuted)
                .multilineTextAlignment(.center)
            Button("Cancel sleep timer") {
                Lights.cancelSleepTimer()
                dismiss()
            }
            .buttonStyle(SecondaryButtonStyle(fillsWidth: true))
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .paperCard(radius: DS.Radius.panel)
    }

    @ViewBuilder private var choices: some View {
        Text("Lights dim gently over the final 2 minutes before switching off.")
            .textRole(.secondary)
            .foregroundStyle(DS.Colors.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach([15, 30, 45, 60], id: \.self) { mins in
                Button {
                    Lights.startSleepTimer(minutes: mins)
                    dismiss()
                } label: {
                    VStack(spacing: 3) {
                        Text("\(mins)")
                            .textRole(.figure)
                            .foregroundStyle(DS.Colors.ink)
                        Text("minutes")
                            .textRole(.caption)
                            .foregroundStyle(DS.Colors.inkMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .paperCard()
                }
                .buttonStyle(PressStyle())
            }
        }

        customTime
            .padding(14)
            .paperCard()
    }

    private var customTime: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Stepper(value: $customMinutes, in: 1...180, step: 5) {
                HStack(spacing: 6) {
                    Text("Custom")
                        .foregroundStyle(DS.Colors.inkMuted)
                    Text("\(customMinutes) min")
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.ink)
                }
                .textRole(.secondary, weight: .medium)
            }
            Button("Start") {
                Lights.startSleepTimer(minutes: customMinutes)
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }
}

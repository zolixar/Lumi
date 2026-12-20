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
    @State private var wallDragStartBrightness: Int?
    @State private var wallDragHUD: Int?
    @Environment(\.openURL) private var openURL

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
        return light.isOn ? light.look.colours[0].color : Color.accent
    }

    var body: some View {
        VStack(spacing: 0) {
            wall
            panel
        }
        .background(Color.skirting.ignoresSafeArea())
        .sheet(isPresented: $showsColours) { ColourSheet() }
        .sheet(isPresented: $showsSleepSheet) { SleepTimerSheet() }
        .onAppear { circadianOn = Lights.isCircadianEnabled }
    }

    // MARK: Wall Hero (with direct drag-to-dim & double-tap power gesture!)

    private var wall: some View {
        ZStack {
            VStack(spacing: 0) {
                Spacer(minLength: 74)
                HStack(alignment: .bottom, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        statusBadges
                        Text(headline)
                            .font(.system(size: 46, weight: .semibold).width(.condensed))
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.opacity)
                            .accessibilityAddTraits(.isHeader)
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)
                        if let action { action.buttonStyle(.bordered).padding(.top, 6) }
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
            .padding(.horizontal, 20)
            .padding(.bottom, 20)

            // Floating HUD pill while dragging vertically on the plaster wall to dim.
            if let hud = wallDragHUD {
                HStack(spacing: 8) {
                    Image(systemName: "sun.max.fill")
                    Text("\(hud)%").monospacedDigit()
                }
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 1) }
                .shadow(color: .black.opacity(0.4), radius: 12)
                .transition(.scale(scale: 0.88).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            GeometryReader { proxy in
                WallView(light: displayedLight, isLive: isConnected || mac.isMovieOn || isRelaying,
                         tapeY: proxy.safeAreaInsets.top + 28)
                    .ignoresSafeArea(edges: .top)
            }
        }
        .contentShape(Rectangle())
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
                    withAnimation(.easeOut(duration: 0.2)) { wallDragHUD = nil }
                }
        )
        .animation(.snappy(duration: 0.16), value: wallDragHUD != nil)
    }

    @ViewBuilder
    private var statusBadges: some View {
        HStack(spacing: 8) {
            if mac.isMovieOn {
                pillBadge(icon: mac.isAudioReactive ? "waveform" : "tv.fill",
                          text: mac.isAudioReactive ? "Movie + Music" : "Live on Mac",
                          colour: .cyan)
            } else if isRelaying {
                pillBadge(icon: "wifi", text: "Via your Mac", colour: .cyan)
            } else if isConnected {
                pillBadge(icon: "dot.radiowaves.left.and.right",
                          text: strip.connectedStripName ?? "ELK-BLEDOM",
                          colour: .green)
            }

            if let endsAt = Lights.activeSleepTimerEndsAt {
                Button { showsSleepSheet = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "moon.zzz.fill").font(.caption2)
                        Text(endsAt, style: .timer).monospacedDigit()
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.black.opacity(0.35), in: Capsule())
                    .overlay { Capsule().strokeBorder(Color.accent.opacity(0.6), lineWidth: 0.8) }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func pillBadge(icon: String, text: String, colour: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(colour).frame(width: 6.5, height: 6.5)
                .shadow(color: colour.opacity(0.9), radius: 3)
            Text(text).font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(.black.opacity(0.32), in: Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.75) }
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
            return AnyView(Button("End movie mode") { mac.attempt { try await mac.stopMovie() } }.disabled(mac.isWorking))
        }
        if isRelaying { return nil }
        return switch strip.link {
        case .notFound: AnyView(Button("Search again") { strip.search(rescan: true) })
        case .disconnected: AnyView(Button("Connect") { strip.start() })
        case .notAllowed:
            AnyView(Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            })
        default: nil
        }
    }

    private var current: Preset? {
        light.isOn ? presets.presets.first { $0.look.matches(light.look) } : nil
    }

    // MARK: Lower Panel

    private var panel: some View {
        VStack(alignment: .leading, spacing: 16) {
            if mac.isMovieOn {
                movieDeck
            } else {
                standardDeck
            }
        }
        .padding(.top, 18)
        .padding(.bottom, 16)
        .background(Color.skirting)
    }

    // MARK: Couch-Side Movie Mode Live Control Deck

    private var movieDeck: some View {
        VStack(alignment: .leading, spacing: 14) {
            if mac.isScreenDark {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("Streaming DRM may be blocking capture. Try raising Dark scene floor or switch browser.")
                        .font(.caption)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 20)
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
                    tint: .accent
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
            .padding(.horizontal, 20)

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Picker("Changes", selection: Binding(
                        get: { mac.movieSettings.reaction ?? .adaptive },
                        set: { mac.updateMovieSettings(.init(reaction: $0)) }
                    )) {
                        Text("Gentle").tag(MovieSettingsPayload.Reaction.gentle)
                        Text("Adaptive").tag(MovieSettingsPayload.Reaction.adaptive)
                        Text("Quick").tag(MovieSettingsPayload.Reaction.quick)
                    }
                    .pickerStyle(.segmented)

                    Picker("Zone", selection: Binding(
                        get: { mac.movieSettings.samplingZone ?? .edges },
                        set: { mac.updateMovieSettings(.init(samplingZone: $0)) }
                    )) {
                        Text("Edges").tag(MovieSettingsPayload.SamplingZone.edges)
                        Text("Whole").tag(MovieSettingsPayload.SamplingZone.fullFrame)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 132)
                }

                Toggle(isOn: Binding(
                    get: { mac.isAudioReactive },
                    set: { mac.updateMovieSettings(.init(isAudioReactive: $0)) }
                )) {
                    Label("React to Mac audio", systemImage: "waveform")
                        .font(.subheadline.weight(.medium))
                }
                .tint(.accent)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.panelStroke, lineWidth: 1)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: Standard Desk & Room Controls

    private var standardDeck: some View {
        VStack(alignment: .leading, spacing: 16) {
            colours.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 20)

            VStack(spacing: 10) {
                PercentSlider(
                    kind: .brightness,
                    value: Binding(get: { light.brightness }, set: { Lights.setBrightness($0) }),
                    tint: activeTint
                )
                if light.mode == .effect || light.mode == .scene {
                    PercentSlider(
                        kind: .speed,
                        value: Binding(get: { light.effectSpeed }, set: { Lights.setEffectSpeed($0) }),
                        tint: .accent
                    )
                }
            }
            .padding(.horizontal, 20)
            .disabled(!Lights.canChange)
            .opacity(Lights.canChange ? 1 : 0.45)

            quickActions.padding(.horizontal, 20)
            modes
            nextAutomation.padding(.horizontal, 20)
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
        HStack(spacing: 8) {
            ForEach(quickSwatches) { swatch in
                Button { Lights.setColour(swatch.rgb, animated: true) } label: {
                    LEDChip(colour: swatch.rgb.color,
                            isSelected: (isConnected || isRelaying) && light.isOn && light.mode == .colour && light.colour == swatch.rgb)
                        .aspectRatio(1, contentMode: .fit)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(swatch.name)
            }
            Button { showsColours = true } label: {
                Image(systemName: "ellipsis")
                    .font(.headline)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.panel, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.panelStroke, lineWidth: 1)
                    }
                    .aspectRatio(1, contentMode: .fit)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("More colours and white warmth")
        }
        .disabled(!Lights.canChange)
        .opacity(Lights.canChange ? 1 : 0.4)
    }

    private var quickActions: some View {
        let sun = CircadianLighting.reading()
        let sleepActive = Lights.activeSleepTimerEndsAt != nil
        return HStack(spacing: 10) {
            Button { showsSleepSheet = true } label: {
                HStack(spacing: 7) {
                    Image(systemName: "moon.zzz.fill")
                        .foregroundStyle(sleepActive ? Color.accent : .secondary)
                    if let end = Lights.activeSleepTimerEndsAt {
                        Text(end, style: .timer).monospacedDigit()
                    } else {
                        Text("Sleep timer")
                    }
                }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(sleepActive ? Color.accent.opacity(0.18) : Color.panel,
                            in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(sleepActive ? Color.accent.opacity(0.7) : Color.panelStroke, lineWidth: 1)
                }
            }
            .buttonStyle(PressStyle())
            .disabled(!Lights.canChange)

            Button {
                circadianOn.toggle()
                Lights.isCircadianEnabled = circadianOn
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "sun.horizon.fill")
                        .foregroundStyle(circadianOn ? sun.look.colour.color : .secondary)
                    Text(circadianOn ? "\(String(sun.kelvin))K Sun" : "Follow Sun")
                        .lineLimit(1)
                }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(circadianOn ? sun.look.colour.color.opacity(0.2) : Color.panel,
                            in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(circadianOn ? sun.look.colour.color.opacity(0.75) : Color.panelStroke, lineWidth: 1)
                }
            }
            .buttonStyle(PressStyle())
            .disabled(!Lights.canChange)
        }
        .foregroundStyle(.white)
    }

    private var modes: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                MovieTile(ledCount: 4).frame(width: 164, height: 100)
                ForEach(presets.presets) { preset in
                    PresetTile(preset: preset).frame(width: 132, height: 100)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 5)
        }
        .scrollIndicators(.hidden)
    }

    private var nextAutomation: some View {
        let upcoming = automations.automations.nextEvent(after: .now)
        return HStack(spacing: 10) {
            Button { screen = .automations } label: {
                HStack(spacing: 12) {
                    if let look = upcoming?.look {
                        Circle()
                            .fill(look.colours[0].color)
                            .frame(width: 11, height: 11)
                            .shadow(color: look.colours[0].color.opacity(0.7), radius: 4)
                    } else {
                        Image(systemName: "clock.fill").foregroundStyle(Color.accent)
                    }
                    Text(nextText(upcoming))
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 15)
                .frame(minHeight: 48)
                .background(Color.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.panelStroke, lineWidth: 1)
                }
            }
            .buttonStyle(PressStyle())

            if let upcoming {
                Button {
                    automations.skipNext(for: upcoming.automation)
                    WidgetBridge.publish()
                } label: {
                    Text("Skip")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.accent)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .background(Color.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.panelStroke, lineWidth: 1)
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
                VStack(spacing: 22) {
                    ColourGrid(selection: strip.light.isOn && strip.light.mode == .colour ? strip.light.colour : nil) { colour in
                        Lights.setColour(colour, animated: false)
                    }

                    KelvinSlider(kelvin: $kelvin) { rgb in
                        Lights.setColour(rgb, animated: false)
                    }

                    PercentSlider(
                        kind: .brightness,
                        value: Binding(get: { strip.light.brightness }, set: { Lights.setBrightness($0) }),
                        tint: strip.light.colour.color
                    )

                    HStack {
                        ColorPicker("Exact colour", selection: Binding(
                            get: { strip.light.colour.color },
                            set: { colour in Lights.setColour(RGB(colour, in: environment), animated: false) }
                        ), supportsOpacity: false)
                    }
                    .padding(14)
                    .background(Color.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.panelStroke, lineWidth: 1)
                    }

                    Button {
                        savingPreset = Preset(name: "", symbol: Preset.symbols[0], look: strip.light.look)
                    } label: {
                        Label("Save current light as a mode", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                    .tint(.accent)
                }
                .padding(20)
                .disabled(!Lights.canChange)
                .opacity(Lights.canChange ? 1 : 0.45)
            }
            .background(Color.skirting)
            .navigationTitle("Colours & Warmth")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $savingPreset) { PresetEditor(preset: $0, isNew: true) }
        }
        .presentationDetents([.height(540), .large])
        .preferredColorScheme(.dark)
    }
}

/// Tactile Sleep Timer bottom sheet with gentle fade-off presets.
private struct SleepTimerSheet: View {
    @State private var customMinutes = 20
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                if let endsAt = Lights.activeSleepTimerEndsAt {
                    VStack(spacing: 8) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.largeTitle)
                            .foregroundStyle(Color.accent)
                        Text(endsAt, style: .timer)
                            .font(.system(size: 46, weight: .semibold).width(.condensed).monospacedDigit())
                        Text("Brightness dims gently over the final 2 minutes before switching off.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Cancel sleep timer", role: .destructive) {
                            Lights.cancelSleepTimer()
                            dismiss()
                        }
                        .buttonStyle(.bordered)
                        .padding(.top, 6)
                    }
                    .panel()
                } else {
                    Text("Lights dim gently over the final 2 minutes before switching off.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach([15, 30, 45, 60], id: \.self) { mins in
                            Button {
                                Lights.startSleepTimer(minutes: mins)
                                dismiss()
                            } label: {
                                VStack(spacing: 4) {
                                    Text("\(mins)")
                                        .font(.system(size: 32, weight: .semibold).width(.condensed).monospacedDigit())
                                    Text("minutes").font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.panelStroke, lineWidth: 1)
                                }
                            }
                            .buttonStyle(PressStyle())
                            .foregroundStyle(.white)
                        }
                    }

                    HStack {
                        Stepper("Custom: \(customMinutes) min", value: $customMinutes, in: 1...180, step: 5)
                        Button("Start") {
                            Lights.startSleepTimer(minutes: customMinutes)
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.accent)
                        .foregroundStyle(Color.skirting)
                    }
                    .panel()
                }

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(Color.skirting)
            .navigationTitle("Sleep timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.height(380)])
        .preferredColorScheme(.dark)
    }
}

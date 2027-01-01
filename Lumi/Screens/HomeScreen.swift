import SwiftUI

struct HomeScreen: View {
    @State private var strip = StripController.shared
    @State private var mac = MacLink.shared
    @State private var presets = PresetStore.shared
    @State private var automations = AutomationStore.shared
    @State private var quickColours = QuickColourStore.shared

    @State private var showsColours = false
    @State private var showsQuickColours = false
    @State private var showsSleepSheet = false
    @AppStorage(Lights.circadianKey) private var circadianOn = false
    @AppStorage(Lights.showFollowSunKey) private var showFollowSun = true
    @State private var pageHeight: CGFloat = 0
    @State private var deckHeight: CGFloat = 0
    /// The wall fills what the controls leave, and is never crushed by them.
    private var wallHeight: CGFloat { max(220, pageHeight - TabDock.reserved - deckHeight - 20) }
    @Environment(Router.self) private var router
    @State private var wallDragStartBrightness: Int?
    @State private var wallDragHUD: Int?
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var tileHeight: CGFloat = 98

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

    /// The colour of the brightness slider: the light itself, or grey while it is off or out of reach.
    private var lightColour: Color? {
        if mac.isMovieOn { return (mac.liveColour ?? RGB(90, 165, 255)).color }
        return Lights.isShowingLight && light.isOn ? light.look.colours[0].color : nil
    }

    var body: some View {
        RoomScreen(title: "Lumi", showsStatus: false) {
            ScrollView {
                VStack(spacing: 12) {
                    wall
                    Group { if mac.isMovieOn { movieDeck } else { standardDeck } }
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { deckHeight = $0 }
                }
                .padding(.vertical, 4)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
            .clearsDock()
        }
        .sheet(isPresented: $showsColours) { ColourSheet() }
        .sheet(isPresented: $showsQuickColours) { NavigationStack { QuickColoursView() } }
        .sheet(isPresented: $showsSleepSheet) { SleepTimerSheet() }
    }

    // MARK: The Wall

    private var wall: some View {
        let shape = RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)

        return ZStack {
            VStack(alignment: .leading, spacing: 0) {
                statusBadges.padding(.top, 56)
                Spacer(minLength: 8)
                HStack(alignment: .bottom, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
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
                .glass(in: Capsule(), backing: DS.Colors.night.opacity(0.62))
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, minHeight: wallHeight)
        .background {
            WallView(light: displayedLight, isLive: isConnected || mac.isMovieOn || isRelaying, tapeY: 28)
        }
        .onLitWall()
        .pictureTile(radius: DS.Radius.card)
        .padding(.horizontal, 16)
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
                        TimelineView(Lights.ticks(to: endsAt)) { context in
                            Text(Lights.countdown(to: endsAt, from: context.date)).monospacedDigit()
                        }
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
        if isRelaying { return !light.isOn ? "Off" : light.look.name(in: presets.presets) }
        return switch strip.link {
        case .connected: !light.isOn ? "Off" : light.look.name(in: presets.presets)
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
            .paperCard()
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
            }
            .padding(14)
            .paperCard()
            .padding(.horizontal, 16)

            quickActions.padding(.horizontal, 16)
            modes
            nextAutomation.padding(.horizontal, 16)
        }
    }

    private var colours: some View {
        HStack(spacing: 7) {
            ForEach(Array(quickColours.colours.enumerated()), id: \.offset) { _, rgb in
                let name = Swatch.name(for: rgb)
                Button { Lights.setColour(rgb, animated: true) } label: {
                    LEDChip(
                        colour: rgb.color,
                        isSelected: (isConnected || isRelaying) && light.isOn && light.mode == .colour && light.colour == rgb
                    )
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 44, maxHeight: 44)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle().inset(by: -7))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(name)
                .contextMenu {
                    Button("Customise quick colours", systemImage: "slider.horizontal.3") {
                        showsQuickColours = true
                    }
                }
            }
            Button { showsColours = true } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DS.Colors.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DS.Colors.tint, in: Circle())
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 44, maxHeight: 44)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle().inset(by: -7))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("More colours and white warmth")
            .contextMenu {
                Button("Customise quick colours", systemImage: "slider.horizontal.3") {
                    showsQuickColours = true
                }
            }
        }
        .disabled(!Lights.canChange)
        .opacity(Lights.canChange ? 1 : 0.6)
    }

    private var quickActions: some View {
        pair {
            Button { showsSleepSheet = true } label: { SleepTile() }
                .buttonStyle(PressStyle())
                .disabled(!Lights.canChange)

            if showFollowSun {
                Button { Lights.isCircadianEnabled = !circadianOn } label: { sunTile }
                    .buttonStyle(PressStyle())
                    .disabled(!Lights.canChange)
                    .accessibilityAddTraits(circadianOn ? .isSelected : [])
            }
        }
        .opacity(Lights.canChange ? 1 : 0.6)
    }

    private var sunTile: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let sun = CircadianLighting.reading(at: context.date)
            UtilityTile(title: "Follow the Sun", detail: circadianOn ? "\(String(sun.kelvin))K · \(sun.brightness)%" : "Off",
                        wash: circadianOn ? DS.Colors.sigGold : nil, isOn: circadianOn) {
                Image(systemName: "sun.horizon.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(DS.Colors.ink)
            }
        }
    }

    private var modes: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                MovieTile(ledCount: 4)
                    .frame(width: tileHeight * 1.55, height: tileHeight)
                ForEach(presets.presets) { preset in
                    PresetTile(preset: preset)
                        .frame(width: tileHeight * 1.35, height: tileHeight)
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
    }

    /// Opens Automations. Skipping sits in a menu of its own, so it isn't pressed by accident.
    private var nextAutomation: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let upcoming = automations.automations.nextEvent(after: context.date)
            HStack(spacing: 0) {
                Button { router.screen = .automations } label: {
                    HStack(spacing: 12) {
                        if let look = upcoming?.look {
                            LightDot(colour: look.colours[0].color, size: 14).frame(width: 24)
                        } else {
                            Image(systemName: "clock")
                                .font(.system(.body, weight: .medium))
                                .foregroundStyle(DS.Colors.ink)
                                .frame(width: 24)
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(upcoming == nil ? "Automations" : "Next")
                                .textRole(.caption)
                                .foregroundStyle(DS.Colors.inkMuted)
                            Text(nextText(upcoming))
                                .textRole(.secondary, weight: .medium)
                                .monospacedDigit()
                                .foregroundStyle(DS.Colors.ink)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.leading, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())

                if let upcoming {
                    Menu {
                        Button("Skip next", systemImage: "forward.end") { router.skipNext(upcoming.automation) }
                        Button("All automations", systemImage: "clock") { router.screen = .automations }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(DS.Colors.ink)
                            .frame(width: 48, height: 48)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Next automation options")
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundStyle(DS.Colors.inkMuted)
                        .padding(.trailing, 16)
                        .accessibilityHidden(true)
                }
            }
            .paperCard()
        }
    }

    private func nextText(_ next: Automation.Event?) -> String {
        guard let next else { return "Set times for your lights" }
        let time = next.date.formatted(date: .omitted, time: .shortened)
        let what = next.look.map { "\($0.name(in: presets.presets)) at \(time)" } ?? "Off at \(time)"
        if Calendar.current.isDateInToday(next.date) { return what }
        return "\(what), \(Calendar.current.isDateInTomorrow(next.date) ? "tomorrow" : next.date.formatted(.dateTime.weekday(.wide)))"
    }
}

/// A quiet tile under the light controls: a picture, a name and how it stands. It has a ring while it is on.
struct UtilityTile<Picture: View>: View {
    var title: String
    var detail: String
    var wash: Color?
    var isOn: Bool
    @ViewBuilder var picture: Picture

    var body: some View {
        HStack(spacing: 9) {
            picture
                .frame(width: 38, height: 38)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .textRole(.secondary, weight: .medium)
                    .foregroundStyle(DS.Colors.ink)
                Text(detail)
                    .textRole(.caption)
                    .monospacedDigit()
                    // Darker on a wash, which lowers the contrast.
                    .foregroundStyle(wash == nil ? DS.Colors.inkMuted : DS.Colors.inkMutedOnGlass)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .cloudCard(wash: wash, radius: DS.Radius.media)
        .overlay {
            RoundedRectangle(cornerRadius: DS.Radius.media, style: .continuous)
                .strokeBorder(DS.Colors.signal, lineWidth: 2)
                .opacity(isOn ? 1 : 0)
        }
        .motion(DS.Motion.press, value: isOn)
        .accessibilityElement(children: .combine)
    }
}

/// The sleep timer, with a small ring that empties while it runs.
private struct SleepTile: View {
    var body: some View {
        if let endsAt = Lights.activeSleepTimerEndsAt {
            TimelineView(Lights.ticks(to: endsAt)) { context in
                UtilityTile(title: "Sleep timer", detail: Lights.countdown(to: endsAt, from: context.date), wash: DS.Colors.sigSleep, isOn: true) {
                    GlassRingMedallion(progress: Lights.sleepTimerFraction(at: context.date), valueText: "", label: "",
                                       color: DS.Colors.sigSleep, highlight: DS.Colors.sigAI, lineWidth: 6, showsValue: false)
                }
            }
        } else {
            UtilityTile(title: "Sleep timer", detail: "Off", isOn: false) {
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(DS.Colors.ink)
            }
        }
    }
}

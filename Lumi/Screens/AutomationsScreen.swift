import SwiftUI

struct AutomationsScreen: View {
    @State private var store = AutomationStore.shared
    @State private var presets = PresetStore.shared
    @State private var mac = MacLink.shared
    @State private var editing: Automation?
    @State private var showsShortcuts = false
    @State private var showsLocation = false
    /// `SolarLocation` lives in the user defaults, so it is read again when its page closes.
    @State private var location = SolarLocation.load()
    @AppStorage(Lights.circadianKey) private var circadianOn = false
    @AppStorage(Lights.showFollowSunKey) private var showFollowSun = true
    @Environment(Router.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var move: Animation? { reduceMotion ? nil : DS.Motion.slide }

    var body: some View {
        RoomScreen(title: "Automations") {
            ScrollView {
                // Every minute, so the marks for the time now never stand still.
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(spacing: 14) {
                        if location == nil, store.automations.contains(where: \.usesSolarAnchor) {
                            SolarCityPrompt { showsLocation = true }
                        }
                        if showFollowSun { circadianCard(at: context.date) }
                        if store.automations.isEmpty { empty(at: context.date) }
                        ForEach(store.automations) { automationCard($0, at: context.date) }
                        if !store.automations.isEmpty { runner }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .clearsDock()
        }
        .sheet(item: $editing) { AutomationEditor(automation: $0, isNew: false) }
        .sheet(isPresented: $showsShortcuts) { ShortcutsHelpView() }
        .sheet(isPresented: $showsLocation, onDismiss: readLocation) {
            NavigationStack { LocationSettingsView() }
        }
        .onAppear(perform: readLocation)
        .onChange(of: router.showsSettings) { readLocation() }
    }

    private func readLocation() { location = SolarLocation.load() }

    // MARK: Follow the Sun

    private func circadianCard(at now: Date) -> some View {
        let reading = CircadianLighting.reading(at: now, location: location)
        let sunriseMins = location.flatMap { SolarTime.sunrise(on: now, latitude: $0.latitude, longitude: $0.longitude) } ?? 7 * 60
        let sunsetMins = location.flatMap { SolarTime.sunset(on: now, latitude: $0.latitude, longitude: $0.longitude) } ?? 19 * 60

        return VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: Binding(get: { circadianOn }, set: { Lights.isCircadianEnabled = $0 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Follow the Sun")
                        .textRole(.heading)
                        .foregroundStyle(DS.Colors.ink)
                    Text("\(reading.phase) · \(String(reading.kelvin))K")
                        .textRole(.caption)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.inkMuted)
                }
            }

            // On the night, because the warmth of daylight would vanish on paper.
            HStack(spacing: 14) {
                GlassRingMedallion(progress: Double(reading.brightness) / 100, valueText: "\(reading.brightness)%", label: "Light",
                                   color: DS.Colors.sigGold, highlight: DS.Colors.sigCoral, lineWidth: 9, nocturnal: true)
                    .frame(width: 88, height: 88)
                SunArcView(sunriseMinutes: sunriseMins, sunsetMinutes: sunsetMins, now: now, tone: reading.look.colour.color)
                    .frame(height: 72)
            }
            .padding(14)
            .background(DS.Gradients.night)
            .onLitWall()
            .pictureTile(radius: DS.Radius.row)

            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(location?.name ?? "No city set")
                        .foregroundStyle(DS.Colors.ink)
                    Text(location == nil ? "Counts on 7:00 and 19:00" : "↑ \(Automation.time(sunriseMins))  ↓ \(Automation.time(sunsetMins))")
                        .foregroundStyle(DS.Colors.inkMuted)
                }
                .textRole(.caption)
                .monospacedDigit()
                Spacer()
                Button(location == nil ? "Set city" : "Change") { showsLocation = true }
                    .buttonStyle(SecondaryButtonStyle(size: .compact))
                    .accessibilityLabel(location == nil ? "Set city" : "Change city")
            }
        }
        .panel()
    }

    // MARK: Automation Card

    private func automationCard(_ automation: Automation, at now: Date) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Button { editing = automation } label: { summary(automation) }
                    .buttonStyle(PressStyle())
                    .accessibilityHint("Edits this automation")

                Toggle(automation.title, isOn: Binding(get: { automation.isEnabled }, set: { isEnabled in
                    var changed = automation
                    changed.isEnabled = isEnabled
                    store.save(changed)
                }))
                .labelsHidden()
                .padding(.top, 2)
            }

            DayBar(automation: automation, now: now)

            HStack(spacing: 8) {
                Text(automation.isCurrentlySkipped ? "Skipped once" : automation.daysText)
                    .textRole(.secondary)
                    .foregroundStyle(DS.Colors.inkMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if automation.isCurrentlySkipped {
                    Button("Resume") { resume(automation) }
                        .buttonStyle(SecondaryButtonStyle(size: .compact))
                } else if automation.isEnabled {
                    Button("Skip next") { router.skipNext(automation.id) }
                        .buttonStyle(SecondaryButtonStyle(size: .compact))
                }
                Menu { actions(automation) } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DS.Colors.ink)
                        .frame(width: 32, height: 32)
                        .background(DS.Colors.tint, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .padding(.vertical, -6)
                .padding(.trailing, -6)
                .accessibilityLabel("Options for \(automation.title)")
            }
        }
        .panel()
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: DS.Radius.media, style: .continuous))
        .contextMenu { actions(automation) }
    }

    /// What it does and when, as one button.
    private func summary(_ automation: Automation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: automation.startAnchor == .sunrise ? "sunrise.fill"
                    : automation.startAnchor == .sunset ? "sunset.fill" : "clock.fill")
                    .accessibilityHidden(true)
                Text(automation.title)
            }
            .textRole(.secondary, weight: .medium)
            .foregroundStyle(DS.Colors.inkMuted)

            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            layout {
                Text(automation.startHeadline)
                    .textRole(.metric)
                    .foregroundStyle(DS.Colors.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let sub = automation.startSublabel {
                    Text(sub)
                        .textRole(.secondary)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.inkMuted)
                }
                if automation.fadeMinutes > 0 {
                    Chip(text: "\(automation.fadeMinutes) min fade")
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 7) {
                LightDot(colour: automation.startLook.colours[0].color)
                Text("\(automation.startLook.name(in: presets.presets)). \(automation.endingText(presets: presets.presets)).")
                    .textRole(.secondary)
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.inkMuted)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(automation.isEnabled ? 1 : 0.6)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func actions(_ automation: Automation) -> some View {
        Button("Edit", systemImage: "slider.horizontal.3") { editing = automation }
        Button("Duplicate", systemImage: "plus.square.on.square") { withAnimation(move) { store.duplicate(automation) } }
            .disabled(!router.canCreateAutomation)
        if automation.isCurrentlySkipped {
            Button("Resume", systemImage: "play") { resume(automation) }
        } else if automation.isEnabled {
            Button("Skip next", systemImage: "forward.end") { router.skipNext(automation.id) }
        }
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive) { withAnimation(move) { store.delete(automation) } }
    }

    private func resume(_ automation: Automation) {
        store.clearSkip(for: automation.id)
        WidgetBridge.publish()
    }

    private func empty(at now: Date) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("No schedules yet")
                    .textRole(.heading)
                    .foregroundStyle(DS.Colors.ink)
                Text("Automate your lights by clock time, sunrise, or sunset, with optional gradual fades.")
                    .textRole(.secondary)
                    .foregroundStyle(DS.Colors.inkMuted)
            }
            DayBar(automation: Automation(), now: now)
            Button("Add a time") { router.createAutomation() }
                .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
        }
        .panel()
    }

    // MARK: What runs them

    private var runner: some View {
        let isSynced = mac.isPaired && mac.hasLatestAutomations
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 11) {
                RowIcon(systemName: isSynced ? "checkmark.circle.fill" : "desktopcomputer")
                VStack(alignment: .leading, spacing: 2) {
                    Text(macTitle)
                        .textRole(.heading)
                        .foregroundStyle(DS.Colors.ink)
                    Text(macDetail)
                        .textRole(.secondary)
                        .foregroundStyle(DS.Colors.inkMuted)
                }
            }

            if !isSynced {
                Button(mac.isPaired ? "Send to your Mac" : "Connect your Mac") {
                    mac.attempt { try await mac.syncAutomations(patient: true) }
                }
                .buttonStyle(SecondaryButtonStyle(fillsWidth: true))
                .disabled(mac.isWorking)
            }

            Rectangle()
                .fill(DS.Colors.hairline)
                .frame(height: 0.5)

            Button { showsShortcuts = true } label: {
                HStack {
                    Text("Run them when your Mac is off")
                        .textRole(.row)
                        .foregroundStyle(DS.Colors.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(.footnote, weight: .semibold))
                        .foregroundStyle(DS.Colors.inkMuted)
                }
                .frame(minHeight: 32)
                .contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(PressStyle())
        }
        .padding(16)
        .cloudCard(radius: DS.Radius.media)
    }

    private var macTitle: String {
        if mac.isWaitingForApproval { return "Click Allow on your Mac" }
        if mac.isWorking { return "Looking for your Mac" }
        if !mac.isPaired { return "Your Mac can run these" }
        return mac.hasLatestAutomations ? "Your Mac runs these" : "Your Mac has an older version"
    }

    private var macDetail: String {
        mac.isPaired && mac.hasLatestAutomations
            ? "They run on time while your Mac is awake and Lumi is open on it. During a film, they wait until movie mode ends."
            : "iPhone apps can’t wake themselves at a set time, so Lumi on your Mac does it. It needs to be awake with Lumi open."
    }
}

/// The warmth of daylight from midnight to midnight, and where the sun is now.
private struct SunArcView: View {
    var sunriseMinutes: Int
    var sunsetMinutes: Int
    var now: Date
    var tone: Color

    private var nowFraction: CGFloat {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        return CGFloat((parts.hour ?? 12) * 60 + (parts.minute ?? 0)) / (24.0 * 60.0)
    }

    var body: some View {
        Canvas { context, size in
            let horizonY = size.height * 0.54
            let amplitude = size.height * 0.36

            var horizon = Path()
            horizon.move(to: CGPoint(x: 0, y: horizonY))
            horizon.addLine(to: CGPoint(x: size.width, y: horizonY))
            context.stroke(horizon, with: .color(DS.Wall.gleam.opacity(0.3)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

            let midFraction = CGFloat(sunriseMinutes + sunsetMinutes) / (2.0 * 24.0 * 60.0)
            func yAt(_ xFrac: CGFloat) -> CGFloat {
                let angle = (xFrac - midFraction) * 2.0 * .pi
                return horizonY - cos(angle) * amplitude
            }

            var curve = Path()
            let samples = 60
            for i in 0...samples {
                let frac = CGFloat(i) / CGFloat(samples)
                let pt = CGPoint(x: frac * size.width, y: yAt(frac))
                if i == 0 { curve.move(to: pt) } else { curve.addLine(to: pt) }
            }
            let warmth = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [
                    RGB(kelvin: 2000).color.opacity(0.65),
                    RGB(kelvin: 2900).color,
                    RGB(kelvin: 6500).color,
                    RGB(kelvin: 2700).color,
                    RGB(kelvin: 2000).color.opacity(0.65),
                ]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: 0)
            )
            var glow = context
            glow.addFilter(.blur(radius: 5))
            glow.opacity = 0.5
            glow.stroke(curve, with: warmth, style: StrokeStyle(lineWidth: 5, lineCap: .round))
            context.stroke(curve, with: warmth, style: StrokeStyle(lineWidth: 3, lineCap: .round))

            // Clear of the edges, where the disc would be cut off just before and after midnight.
            let sunPt = CGPoint(x: min(max(nowFraction * size.width, 7), size.width - 7), y: yAt(nowFraction))
            let dot = Path(ellipseIn: CGRect(x: sunPt.x - 6, y: sunPt.y - 6, width: 12, height: 12))
            glow.fill(dot, with: .color(tone))
            context.fill(dot, with: .color(tone))
            context.stroke(dot, with: .color(DS.Wall.gleam), lineWidth: 2)
        }
        .accessibilityHidden(true)
    }
}

private struct ShortcutsHelpView: View {
    private let steps: [(String, String)] = [
        ("1.circle.fill", "In Shortcuts, add an automation for a time of day."),
        ("2.circle.fill", "Use the same time as in Lumi, and choose Run Immediately."),
        ("3.circle.fill", "Add Lumi’s Run Lumi Automations action."),
        ("4.circle.fill", "Repeat for each start and end time."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, item in
                            HStack(spacing: 12) {
                                RowIcon(systemName: item.0)
                                Text(item.1)
                                    .textRole(.body)
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 13)

                            if index < steps.count - 1 {
                                RowDivider(isIndented: true)
                            }
                        }
                    }
                    .paperCard()

                    Text("At each time, Lumi sets the lights to whatever your automations call for. Your iPhone needs to be near the strip.")
                        .textRole(.caption)
                        .foregroundStyle(DS.Colors.inkMuted)
                        .padding(.horizontal, 4)

                    Button("Open Shortcuts") {
                        if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                    }
                    .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
                }
                .padding(20)
            }
            .onAppCanvas()
            .navigationTitle("Without your Mac")
            .navigationBarTitleDisplayMode(.inline)
            .doneButton()
        }
    }
}

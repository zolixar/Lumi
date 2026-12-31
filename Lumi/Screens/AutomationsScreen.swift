import SwiftUI

struct AutomationsScreen: View {
    @State private var store = AutomationStore.shared
    @State private var mac = MacLink.shared
    @State private var editing: Automation?
    @State private var creating: Automation?
    @State private var showsShortcuts = false
    @State private var showsLocation = false
    @State private var circadianOn = Lights.isCircadianEnabled
    @AppStorage(Lights.showFollowSunKey) private var showFollowSun = true

    var body: some View {
        RoomScreen(title: "Automations") {
            CircleIconButton(systemName: "plus", accessibilityLabel: "New automation") {
                creating = Automation()
            }
            .disabled(store.automations.count >= AutomationStore.limit)
            .opacity(store.automations.count >= AutomationStore.limit ? 0.6 : 1)
        } content: {
            ScrollView {
                VStack(spacing: 14) {
                    if showFollowSun { circadianCard }
                    if store.automations.isEmpty { empty }
                    ForEach(store.automations) { automation in
                        automationCard(automation)
                    }
                    if !store.automations.isEmpty { runner }
                }
                .padding(20)
            }
        }
        .sheet(item: $editing) { AutomationEditor(automation: $0, isNew: false) }
        .sheet(item: $creating) { AutomationEditor(automation: $0, isNew: true) }
        .sheet(isPresented: $showsShortcuts) { ShortcutsHelpView() }
        .sheet(isPresented: $showsLocation) {
            NavigationStack { LocationSettingsView() }
        }
        .onAppear { circadianOn = Lights.isCircadianEnabled }
    }

    // MARK: Follow the Sun Hero Card

    private var circadianCard: some View {
        let location = SolarLocation.load()
        let reading = CircadianLighting.reading(location: location)
        let sunriseMins = location.flatMap { SolarTime.sunrise(on: .now, latitude: $0.latitude, longitude: $0.longitude) } ?? 7 * 60
        let sunsetMins = location.flatMap { SolarTime.sunset(on: .now, latitude: $0.latitude, longitude: $0.longitude) } ?? 19 * 60

        return VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: Binding(get: { circadianOn }, set: { on in
                circadianOn = on
                Lights.isCircadianEnabled = on
            })) {
                HStack(alignment: .center, spacing: 12) {
                    RowIcon(systemName: "sun.horizon.fill")
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Follow the Sun")
                            .textRole(.heading)
                            .foregroundStyle(DS.Colors.ink)
                        Text("\(reading.phase) · \(String(reading.kelvin))K · \(reading.brightness)%")
                            .textRole(.caption)
                            .monospacedDigit()
                            .foregroundStyle(DS.Colors.inkMuted)
                    }
                }
            }

            // On the dark wall, because the warmth of daylight would vanish on paper.
            SunArcView(sunriseMinutes: sunriseMins, sunsetMinutes: sunsetMins, tone: reading.look.colour.color)
                .frame(height: 54)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(DS.Wall.top)
                .pictureTile(radius: DS.Radius.row)

            HStack {
                Text("\(location?.name ?? "Default sun times") · ↑ \(Automation.time(sunriseMins))  ↓ \(Automation.time(sunsetMins))")
                    .textRole(.caption)
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.inkMuted)
                Spacer()
                Button(location == nil ? "Set city" : "Change") { showsLocation = true }
                    .buttonStyle(SecondaryButtonStyle(size: .compact))
            }
        }
        .panel()
    }

    // MARK: Automation Card

    private func automationCard(_ automation: Automation) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 11) {
                HStack(spacing: 11) {
                    RowIcon(
                        systemName: automation.startAnchor == .sunrise ? "sunrise.fill"
                            : automation.startAnchor == .sunset ? "sunset.fill"
                            : "clock.fill"
                    )
                    Text(automation.title)
                        .textRole(.heading)
                        .foregroundStyle(DS.Colors.ink)
                }
                .opacity(automation.isEnabled ? 1 : 0.6)

                Spacer(minLength: 8)

                Toggle(automation.title, isOn: Binding(get: { automation.isEnabled }, set: { isEnabled in
                    var changed = automation
                    changed.isEnabled = isEnabled
                    store.save(changed)
                }))
                .labelsHidden()
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(automation.startHeadline)
                    .textRole(.figure)
                    .foregroundStyle(DS.Colors.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                if let sub = automation.startSublabel {
                    Text("(\(sub))")
                        .textRole(.caption)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.inkMuted)
                }

                Spacer(minLength: 4)

                if automation.fadeMinutes > 0 {
                    Chip(text: "\(automation.fadeMinutes) min fade")
                }
            }
            .opacity(automation.isEnabled ? 1 : 0.6)

            VStack(alignment: .leading, spacing: 6) {
                Text("\(automation.startLook.name). \(automation.endingText).")
                    .textRole(.secondary)
                    .foregroundStyle(DS.Colors.inkMuted)
                    .multilineTextAlignment(.leading)

                HStack {
                    Text(automation.daysText)
                        .textRole(.secondary)
                        .foregroundStyle(DS.Colors.inkMuted)
                    Spacer()
                    if automation.isCurrentlySkipped {
                        Button("Resume") {
                            store.clearSkip(for: automation.id)
                            WidgetBridge.publish()
                        }
                        .buttonStyle(SecondaryButtonStyle(size: .compact))
                    } else if automation.isEnabled {
                        Button("Skip next") {
                            store.skipNext(for: automation.id)
                            WidgetBridge.publish()
                        }
                        .buttonStyle(SecondaryButtonStyle(size: .compact))
                    }
                }
            }
            .opacity(automation.isEnabled ? 1 : 0.6)

            DayBar(automation: automation)
        }
        .panel()
        .contentShape(RoundedRectangle(cornerRadius: DS.Radius.panel, style: .continuous))
        .onTapGesture { editing = automation }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                RowIcon(systemName: "clock.badge.plus")
                VStack(alignment: .leading, spacing: 2) {
                    Text("No schedules yet")
                        .textRole(.heading)
                        .foregroundStyle(DS.Colors.ink)
                    Text("Automate your lights by clock time, sunrise, or sunset — with optional gradual fades.")
                        .textRole(.secondary)
                        .foregroundStyle(DS.Colors.inkMuted)
                }
            }
            DayBar(automation: Automation())
            Button("Add a time") { creating = Automation() }
                .buttonStyle(PrimaryButtonStyle(fillsWidth: true))
        }
        .panel()
    }

    // MARK: What runs them

    private var runner: some View {
        let isSynced = mac.isPaired && mac.hasLatestAutomations
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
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
                .padding(.vertical, 2)
                .contentShape(Rectangle().inset(by: -12))
            }
            .buttonStyle(.plain)
        }
        .panel()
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
    var tone: Color

    private var nowFraction: CGFloat {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: .now)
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
            context.stroke(curve, with: .linearGradient(
                Gradient(colors: [
                    RGB(kelvin: 2000).color.opacity(0.65),
                    RGB(kelvin: 2900).color,
                    RGB(kelvin: 6500).color,
                    RGB(kelvin: 2700).color,
                    RGB(kelvin: 2000).color.opacity(0.65),
                ]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: 0)
            ), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

            let sunPt = CGPoint(x: nowFraction * size.width, y: yAt(nowFraction))
            let dot = CGRect(x: sunPt.x - 4.5, y: sunPt.y - 4.5, width: 9, height: 9)
            context.fill(Path(ellipseIn: dot), with: .color(tone))
            context.stroke(Path(ellipseIn: dot), with: .color(DS.Wall.gleam), lineWidth: 1.5)
        }
        .accessibilityHidden(true)
    }
}

private struct ShortcutsHelpView: View {
    @Environment(\.dismiss) private var dismiss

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
                    .paperCard(radius: DS.Radius.list)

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
            .onCanvas()
            .navigationTitle("Without your Mac")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

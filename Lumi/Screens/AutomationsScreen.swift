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
            DSCircleIconButton(systemName: "plus", accessibilityLabel: "New automation") {
                creating = Automation()
            }
            .disabled(store.automations.count >= AutomationStore.limit)
            .opacity(store.automations.count >= AutomationStore.limit ? 0.45 : 1)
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
            HStack(alignment: .center, spacing: 12) {
                TintedIconTile(
                    systemName: "sun.horizon.fill",
                    color: circadianOn ? DS.Colors.green : DS.Colors.amber,
                    size: 36,
                    iconSize: 17,
                    cornerRadius: DS.Radius.iconTile
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text("Follow the Sun")
                        .font(DS.Font.cardTitle(16))
                        .foregroundStyle(DS.Colors.ink)
                    Text("\(reading.phase) · \(String(reading.kelvin))K · \(reading.brightness)%")
                        .font(DS.Font.rowMetric(12.5))
                        .foregroundStyle(DS.Colors.inkMuted)
                }
                Spacer(minLength: 4)
                Toggle("Follow the Sun", isOn: Binding(get: { circadianOn }, set: { on in
                    withAnimation(DS.Motion.standard) {
                        circadianOn = on
                        Lights.isCircadianEnabled = on
                    }
                }))
                .labelsHidden()
                .tint(DS.Colors.iosGreen)
            }

            // Always-dark recessed showcase well so the glowing Kelvin arc pops in both Light and Dark modes.
            SunArcView(sunriseMinutes: sunriseMins, sunsetMinutes: sunsetMins, tone: reading.look.colour.color)
                .frame(height: 54)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    DS.Colors.showcaseGradient,
                    in: RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: DS.Radius.action, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
                }

            HStack {
                Text("\(location?.name ?? "Default sun times") · ↑ \(Automation.time(sunriseMins))  ↓ \(Automation.time(sunsetMins))")
                    .font(DS.Font.rowMetric(12))
                    .foregroundStyle(DS.Colors.inkFaint)
                Spacer()
                Button(location == nil ? "Set city" : "Change") { showsLocation = true }
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.Colors.ink)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(DS.Colors.well, in: Capsule())
                    .overlay(Capsule().strokeBorder(DS.Colors.hair, lineWidth: 1))
                    .buttonStyle(PressStyle())
            }
        }
        .panel(highlighted: circadianOn)
    }

    // MARK: Automation Rule Card (Section 9.2 Blueprint)

    private func automationCard(_ automation: Automation) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            // Row 1: Icon + Title + Toggle (full horizontal breathing room, zero title truncation)
            HStack(alignment: .center, spacing: 11) {
                TintedIconTile(
                    systemName: automation.startAnchor == .sunrise ? "sunrise.fill"
                        : automation.startAnchor == .sunset ? "sunset.fill"
                        : "clock.fill",
                    color: automation.startLook.colours[0].color,
                    size: 34,
                    iconSize: 15,
                    cornerRadius: DS.Radius.iconTile
                )

                Text(automation.title)
                    .font(DS.Font.cardTitle(16))
                    .foregroundStyle(DS.Colors.ink)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Toggle(automation.title, isOn: Binding(get: { automation.isEnabled }, set: { isEnabled in
                    var changed = automation
                    changed.isEnabled = isEnabled
                    store.save(changed)
                }))
                .labelsHidden()
                .tint(DS.Colors.iosGreen)
            }
            .opacity(automation.isEnabled ? 1 : 0.52)

            // Row 2: Full-width hero time + resolved clock + compact single-line fade pill
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(automation.startHeadline)
                    .font(DS.Font.metric(29))
                    .tracking(-0.8)
                    .foregroundStyle(DS.Colors.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if let sub = automation.startSublabel {
                    Text("(\(sub))")
                        .font(DS.Font.rowMetric(13))
                        .foregroundStyle(DS.Colors.inkFaint)
                }

                Spacer(minLength: 4)

                if automation.fadeMinutes > 0 {
                    DSPillBadge(text: "\(automation.fadeMinutes)M FADE", tone: .neutral)
                }
            }
            .opacity(automation.isEnabled ? 1 : 0.52)

            VStack(alignment: .leading, spacing: 6) {
                Text("\(automation.startLook.name). \(automation.endingText).")
                    .font(.system(size: 13.5))
                    .foregroundStyle(DS.Colors.inkMuted)
                    .multilineTextAlignment(.leading)

                HStack {
                    Text(automation.daysText)
                        .font(DS.Font.rowMetric(12.5))
                        .foregroundStyle(DS.Colors.inkFaint)
                    Spacer()
                    if automation.isCurrentlySkipped {
                        Button("Resume") {
                            store.clearSkip(for: automation.id)
                            WidgetBridge.publish()
                        }
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(DS.Colors.greenLift)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(DS.Colors.greenTint, in: Capsule())
                        .buttonStyle(PressStyle())
                    } else if automation.isEnabled {
                        Button("Skip next") {
                            store.skipNext(for: automation.id)
                            WidgetBridge.publish()
                        }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(DS.Colors.inkMuted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(DS.Colors.well, in: Capsule())
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .opacity(automation.isEnabled ? 1 : 0.52)

            DayBar(automation: automation)
        }
        .panel()
        .contentShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))
        .onTapGesture { editing = automation }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                TintedIconTile(systemName: "clock.badge.plus", color: DS.Colors.indigo, size: 38, iconSize: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text("No schedules yet")
                        .font(DS.Font.cardTitle(16))
                        .foregroundStyle(DS.Colors.ink)
                    Text("Automate your lights by clock time, sunrise, or sunset — with optional gradual fades.")
                        .font(.subheadline)
                        .foregroundStyle(DS.Colors.inkMuted)
                }
            }
            DayBar(automation: Automation())
            Button("Add a time") { creating = Automation() }
                .buttonStyle(DSPrimaryButtonStyle())
        }
        .panel()
    }

    // MARK: What runs them

    private var runner: some View {
        let isSynced = mac.isPaired && mac.hasLatestAutomations
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
                TintedIconTile(
                    systemName: isSynced ? "checkmark.circle.fill" : "desktopcomputer",
                    color: isSynced ? DS.Colors.green : DS.Colors.cyan,
                    size: 34,
                    iconSize: 16
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(macTitle)
                        .font(DS.Font.cardTitle(15.5))
                        .foregroundStyle(DS.Colors.ink)
                    Text(macDetail)
                        .font(.subheadline)
                        .foregroundStyle(DS.Colors.inkMuted)
                }
            }

            if !isSynced {
                Button(mac.isPaired ? "Send to your Mac" : "Connect your Mac") {
                    mac.attempt { try await mac.syncAutomations(patient: true) }
                }
                .buttonStyle(DSRecessedButtonStyle())
                .disabled(mac.isWorking)
            }

            Rectangle()
                .fill(DS.Colors.hairSoft)
                .frame(height: 1)

            Button { showsShortcuts = true } label: {
                HStack {
                    Text("Run them when your Mac is off")
                        .font(DS.Font.rowLabel(14))
                        .foregroundStyle(DS.Colors.ink)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DS.Colors.inkFaint)
                }
                .padding(.vertical, 2)
            }
            .buttonStyle(.plain)
        }
        .panel(highlighted: isSynced)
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

/// Delicate custom sun-arc diagram illustrating the circadian daylight curve and current sun position.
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
            let horizonY = size.height * 0.64
            let amplitude = size.height * 0.42

            var horizon = Path()
            horizon.move(to: CGPoint(x: 0, y: horizonY))
            horizon.addLine(to: CGPoint(x: size.width, y: horizonY))
            context.stroke(horizon, with: .color(.white.opacity(0.14)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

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
            let halo = CGRect(x: sunPt.x - 11, y: sunPt.y - 11, width: 22, height: 22)
            context.fill(Path(ellipseIn: halo), with: .radialGradient(
                Gradient(colors: [tone.opacity(0.8), tone.opacity(0)]),
                center: sunPt, startRadius: 0, endRadius: 11
            ))
            let dot = CGRect(x: sunPt.x - 4.5, y: sunPt.y - 4.5, width: 9, height: 9)
            context.fill(Path(ellipseIn: dot), with: .color(tone))
            context.stroke(Path(ellipseIn: dot), with: .color(.white), lineWidth: 1.5)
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
                                TintedIconTile(systemName: item.0, color: DS.Colors.indigo, size: 30, iconSize: 15, cornerRadius: 9)
                                Text(item.1)
                                    .font(.system(size: 14.5, weight: .medium))
                                    .foregroundStyle(DS.Colors.ink)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 13)

                            if index < steps.count - 1 {
                                Rectangle()
                                    .fill(DS.Colors.hairSoft)
                                    .frame(height: 1)
                                    .padding(.leading, 58)
                            }
                        }
                    }
                    .topLitCard(radius: DS.Radius.card)

                    Text("At each time, Lumi sets the lights to whatever your automations call for. Your iPhone needs to be near the strip.")
                        .font(.caption)
                        .foregroundStyle(DS.Colors.inkFaint)
                        .padding(.horizontal, 4)

                    Button("Open Shortcuts") {
                        if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                    }
                    .buttonStyle(DSPrimaryButtonStyle())
                }
                .padding(20)
            }
            .background(DS.Colors.ground.ignoresSafeArea())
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

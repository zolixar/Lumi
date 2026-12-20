import SwiftUI

struct AutomationsScreen: View {
    @State private var store = AutomationStore.shared
    @State private var mac = MacLink.shared
    @State private var editing: Automation?
    @State private var creating: Automation?
    @State private var showsShortcuts = false
    @State private var showsLocation = false
    @State private var circadianOn = Lights.isCircadianEnabled

    var body: some View {
        RoomScreen(title: "Automations") {
            Button("New automation", systemImage: "plus") { creating = Automation() }
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .frame(width: 44, height: 36)
                .disabled(store.automations.count >= AutomationStore.limit)
        } content: {
            ScrollView {
                VStack(spacing: 14) {
                    circadianCard
                    if store.automations.isEmpty { empty }
                    ForEach(store.automations) { automation in
                        Button { editing = automation } label: { row(automation) }
                            .buttonStyle(PressStyle())
                            .overlay(alignment: .topTrailing) {
                                Toggle(automation.title, isOn: Binding(get: { automation.isEnabled }, set: { isEnabled in
                                    var changed = automation
                                    changed.isEnabled = isEnabled
                                    store.save(changed)
                                }))
                                .labelsHidden()
                                .padding(16)
                            }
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
                .preferredColorScheme(.dark)
        }
        .onAppear { circadianOn = Lights.isCircadianEnabled }
    }

    // MARK: Follow the Sun Hero Card

    private var circadianCard: some View {
        let location = SolarLocation.load()
        let reading = CircadianLighting.reading(location: location)
        let sunriseMins = location.flatMap { SolarTime.sunrise(on: .now, latitude: $0.latitude, longitude: $0.longitude) } ?? 7 * 60
        let sunsetMins = location.flatMap { SolarTime.sunset(on: .now, latitude: $0.latitude, longitude: $0.longitude) } ?? 19 * 60

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Follow the Sun", systemImage: "sun.horizon.fill")
                        .font(.headline)
                        .foregroundStyle(reading.look.colour.color)
                    Text("\(reading.phase) · \(String(reading.kelvin))K · \(reading.brightness)% brightness")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
                Toggle("Follow the Sun", isOn: Binding(get: { circadianOn }, set: { on in
                    circadianOn = on
                    Lights.isCircadianEnabled = on
                }))
                .labelsHidden()
                .tint(.accent)
            }

            SunArcView(sunriseMinutes: sunriseMins, sunsetMinutes: sunsetMins, tone: reading.look.colour.color)
                .frame(height: 46)

            HStack {
                Text("\(location?.name ?? "Default sun times") · ↑ \(Automation.time(sunriseMins))  ↓ \(Automation.time(sunsetMins))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Button(location == nil ? "Set city" : "Change") { showsLocation = true }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accent)
            }
        }
        .panel()
    }

    // MARK: Automation Row

    private func row(_ automation: Automation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(automation.title).font(.headline)
                    if let fade = automation.fadeText {
                        Text(fade)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accent.opacity(0.2), in: Capsule())
                            .foregroundStyle(Color.accent)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(automation.startHeadline)
                        .font(.system(size: 36, weight: .semibold).width(.condensed).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if let sub = automation.startSublabel {
                        Text("(\(sub))")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Text("\(automation.startLook.name). \(automation.endingText).")
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
                HStack {
                    Text(automation.daysText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if automation.isCurrentlySkipped {
                        Button("Resume") {
                            store.clearSkip(for: automation.id)
                            WidgetBridge.publish()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accent)
                    } else if automation.isEnabled {
                        Button("Skip next") {
                            store.skipNext(for: automation.id)
                            WidgetBridge.publish()
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .opacity(automation.isEnabled ? 1 : 0.55)
            DayBar(automation: automation)
        }
        .panel()
        .contentShape(Rectangle())
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Schedule when your lights turn on by clock time, sunrise, or sunset — with optional gradual fades.")
            DayBar(automation: Automation())
            Button("Add a time") { creating = Automation() }
                .buttonStyle(.borderedProminent)
                .foregroundStyle(Color.skirting)
        }
        .panel()
    }

    // MARK: What runs them

    private var runner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(macTitle, systemImage: mac.isPaired && mac.hasLatestAutomations ? "checkmark.circle.fill" : "desktopcomputer")
                .font(.headline)
                .foregroundStyle(mac.isPaired && mac.hasLatestAutomations ? Color.accent : .white)
            Text(macDetail).font(.subheadline).foregroundStyle(.secondary)
            if !mac.isPaired || !mac.hasLatestAutomations {
                Button(mac.isPaired ? "Send to your Mac" : "Connect your Mac") {
                    mac.attempt { try await mac.syncAutomations(patient: true) }
                }
                .buttonStyle(.bordered)
                .disabled(mac.isWorking)
            }
            Divider()
            Button("Run them when your Mac is off") { showsShortcuts = true }
                .font(.subheadline.weight(.medium))
                .frame(minHeight: 32)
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
            let horizonY = size.height * 0.66
            let amplitude = size.height * 0.44

            // Subtle horizon line.
            var horizon = Path()
            horizon.move(to: CGPoint(x: 0, y: horizonY))
            horizon.addLine(to: CGPoint(x: size.width, y: horizonY))
            context.stroke(horizon, with: .color(.white.opacity(0.14)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

            // Sine curve across 24 hours peaking at solar noon.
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
                    RGB(kelvin: 2000).color.opacity(0.6),
                    RGB(kelvin: 2900).color,
                    RGB(kelvin: 6500).color,
                    RGB(kelvin: 2700).color,
                    RGB(kelvin: 2000).color.opacity(0.6),
                ]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: 0)
            ), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

            // Glowing sun marker at current time.
            let sunPt = CGPoint(x: nowFraction * size.width, y: yAt(nowFraction))
            let halo = CGRect(x: sunPt.x - 10, y: sunPt.y - 10, width: 20, height: 20)
            context.fill(Path(ellipseIn: halo), with: .radialGradient(
                Gradient(colors: [tone.opacity(0.75), tone.opacity(0)]),
                center: sunPt, startRadius: 0, endRadius: 10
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

    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section {
                        Label("In Shortcuts, add an automation for a time of day.", systemImage: "1.circle.fill")
                        Label("Use the same time as in Lumi, and choose Run Immediately.", systemImage: "2.circle.fill")
                        Label("Add Lumi’s Run Lumi Automations action.", systemImage: "3.circle.fill")
                        Label("Repeat for each start and end time.", systemImage: "4.circle.fill")
                    } footer: {
                        Text("At each time, Lumi sets the lights to whatever your automations call for. Your iPhone needs to be near the strip.")
                    }
                    Button("Open Shortcuts") {
                        if let url = URL(string: "shortcuts://") { UIApplication.shared.open(url) }
                    }
                }
                .listRowBackground(Color.panel)
            }
            .scrollContentBackground(.hidden)
            .background(Color.skirting)
            .navigationTitle("Without your Mac")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}

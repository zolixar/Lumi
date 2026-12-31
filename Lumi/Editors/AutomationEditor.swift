import SwiftUI

struct AutomationEditor: View {
    @State var automation: Automation
    var isNew: Bool
    @State private var presets = PresetStore.shared
    @State private var showsLocation = false
    @State private var location = SolarLocation.load()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 14) {
                        TextField("Name, such as Evening", text: $automation.name)
                            .textRole(.body)
                            .field()
                        days
                    }
                    .panel()

                    section("Turn on", footer: solarNote(automation.startAnchor)) {
                        timing(anchor: $automation.startAnchor, fixed: $automation.start, offset: $automation.startOffset,
                               resolved: automation.resolvedStart(location: location))
                        divider
                        lookLink("Turn on with", $automation.startLook)
                    }

                    // Below the choice that brings it up, so nothing moves under the finger.
                    if location == nil, automation.startAnchor != .fixed {
                        SolarCityPrompt { showsLocation = true }
                    }

                    section("End", footer: automation.endsNextDay ? "Ends the next day." : nil) {
                        SegmentedControl(options: [
                            .init(value: Automation.Ending.off, title: "Turn off"),
                            .init(value: Automation.Ending.change, title: "Change"),
                            .init(value: Automation.Ending.nothing, title: "Leave on"),
                        ], selection: $automation.ending)
                        if automation.ending != .nothing {
                            timing(anchor: $automation.endAnchor, fixed: $automation.end, offset: $automation.endOffset,
                                   resolved: automation.resolvedEnd(location: location))
                        }
                        if automation.ending == .change {
                            divider
                            lookLink("Change to", $automation.endLook)
                        }
                    }

                    if location == nil, automation.startAnchor == .fixed, automation.usesSolarAnchor {
                        SolarCityPrompt { showsLocation = true }
                    }

                    section("Gradual fade", footer: "Brightness and colour ramp smoothly when your Mac runs this, or while Lumi is open.") {
                        SegmentedControl(options: [
                            .init(value: 0, title: "Instant"),
                            .init(value: 5, title: "5 min"),
                            .init(value: 15, title: "15 min"),
                            .init(value: 30, title: "30 min"),
                        ], selection: $automation.fadeMinutes)
                        .monospacedDigit()
                    }

                    if !isNew {
                        Button("Delete automation", role: .destructive) {
                            AutomationStore.shared.delete(automation)
                            dismiss()
                        }
                        .buttonStyle(SecondaryButtonStyle(fillsWidth: true, isDestructive: true))
                    }
                }
                .padding(20)
            }
            .onAppCanvas()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? "New automation" : "Edit automation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        automation.name = automation.name.trimmingCharacters(in: .whitespaces)
                        automation.skipUntil = nil
                        AutomationStore.shared.save(automation)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(automation.days.isEmpty)
                }
            }
            .sheet(isPresented: $showsLocation, onDismiss: { location = SolarLocation.load() }) {
                NavigationStack { LocationSettingsView() }
            }
        }
    }

    private func section(_ title: String, footer: String? = nil, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GroupLabel(title: title).padding(.horizontal, 4)
            VStack(alignment: .leading, spacing: 14) { content() }.panel()
            if let footer {
                Text(footer)
                    .textRole(.caption)
                    .monospacedDigit()
                    .foregroundStyle(DS.Colors.inkMuted)
                    .padding(.horizontal, 4)
            }
        }
    }

    private var divider: some View { Rectangle().fill(DS.Colors.hairline).frame(height: 0.5) }

    // MARK: When

    @ViewBuilder
    private func timing(anchor: Binding<Automation.TimeAnchor>, fixed: Binding<Int>, offset: Binding<Int>, resolved: Int) -> some View {
        SegmentedControl(options: [
            .init(value: Automation.TimeAnchor.fixed, title: "Clock time"),
            .init(value: Automation.TimeAnchor.sunrise, title: "Sunrise"),
            .init(value: Automation.TimeAnchor.sunset, title: "Sunset"),
        ], selection: anchor)

        if anchor.wrappedValue == .fixed {
            DatePicker("Time", selection: time(fixed), displayedComponents: .hourAndMinute)
                .textRole(.row)
                .foregroundStyle(DS.Colors.ink)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    ForEach([-30, -15, 0, 15, 30], id: \.self) { minutes in
                        let isChosen = offset.wrappedValue == minutes
                        Button { offset.wrappedValue = minutes } label: {
                            Text(minutes == 0 ? "0" : minutes < 0 ? "−\(-minutes)m" : "+\(minutes)m")
                                .textRole(.secondary, weight: .medium)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .foregroundStyle(isChosen ? DS.Colors.onSignal : DS.Colors.ink)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(isChosen ? DS.Colors.signal : DS.Colors.tint, in: Capsule())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(offsetLabel(anchor: anchor.wrappedValue, offset: minutes))
                        .accessibilityAddTraits(isChosen ? .isSelected : [])
                    }
                }
                Stepper(value: offset, in: -90...90, step: 5) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Automation.time(resolved))
                            .textRole(.heading)
                            .foregroundStyle(DS.Colors.ink)
                        Text(offsetLabel(anchor: anchor.wrappedValue, offset: offset.wrappedValue))
                            .textRole(.caption)
                            .foregroundStyle(DS.Colors.inkMuted)
                    }
                    .monospacedDigit()
                }
            }
        }
    }

    private func offsetLabel(anchor: Automation.TimeAnchor, offset: Int) -> String {
        let word = anchor == .sunrise ? "sunrise" : "sunset"
        if offset == 0 { return "At \(word)" }
        return offset < 0 ? "\(abs(offset)) min before \(word)" : "\(offset) min after \(word)"
    }

    private func solarNote(_ anchor: Automation.TimeAnchor) -> String? {
        guard anchor != .fixed, let location else { return nil }
        return "Worked out on this iPhone for \(location.name)."
    }

    private var days: some View {
        HStack(spacing: 6) {
            ForEach(Automation.weekdays, id: \.self) { day in
                let isOn = automation.days.contains(day)
                Button {
                    if isOn { automation.days.remove(day) } else { automation.days.insert(day) }
                } label: {
                    Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day - 1])
                        .textRole(.secondary, weight: .semibold)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(isOn ? DS.Colors.onSignal : DS.Colors.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? DS.Colors.signal : DS.Colors.tint, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        // Seven in a row leave no space for larger letters.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(get: { Automation.date(minutes.wrappedValue) }, set: { minutes.wrappedValue = Automation.minutes($0) })
    }

    // MARK: Which light

    private func lookLink(_ title: String, _ look: Binding<Look>) -> some View {
        NavigationLink {
            LookPage(title: title, look: look)
        } label: {
            HStack(spacing: 12) {
                LEDChip(colour: look.wrappedValue.colours[0].color).frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(look.wrappedValue.name(in: presets.presets))
                        .textRole(.row)
                        .foregroundStyle(DS.Colors.ink)
                    Text(look.wrappedValue.cue)
                        .textRole(.caption)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.inkMuted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(DS.Colors.inkMuted)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Light: \(look.wrappedValue.name(in: presets.presets)), \(look.wrappedValue.cue)")
    }
}

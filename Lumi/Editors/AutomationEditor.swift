import SwiftUI

struct AutomationEditor: View {
    @State var automation: Automation
    var isNew: Bool
    @State private var showsLocation = false
    @Environment(\.dismiss) private var dismiss

    private var solarLocation: SolarLocation? { SolarLocation.load() }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        TextField("Name, such as Evening", text: $automation.name)
                            .font(DS.Font.rowLabel(15))
                        days
                            .padding(.vertical, 4)
                    }

                    Section {
                        Picker("When", selection: $automation.startAnchor) {
                            Text("Clock time").tag(Automation.TimeAnchor.fixed)
                            Text("Sunrise").tag(Automation.TimeAnchor.sunrise)
                            Text("Sunset").tag(Automation.TimeAnchor.sunset)
                        }
                        .pickerStyle(.segmented)

                        if automation.startAnchor == .fixed {
                            DatePicker("Time", selection: time($automation.start), displayedComponents: .hourAndMinute)
                        } else {
                            offsetRow(anchor: automation.startAnchor, offset: $automation.startOffset, resolved: automation.resolvedStart())
                        }
                        lookLink("Turn on with", $automation.startLook)
                    } header: {
                        Text("Turn on")
                    } footer: {
                        if automation.startAnchor != .fixed {
                            solarFooter
                        }
                    }

                    Section {
                        Picker("At the end", selection: $automation.ending) {
                            Text("Turn off").tag(Automation.Ending.off)
                            Text("Change the light").tag(Automation.Ending.change)
                            Text("Leave it on").tag(Automation.Ending.nothing)
                        }
                        if automation.ending != .nothing {
                            Picker("When", selection: $automation.endAnchor) {
                                Text("Clock time").tag(Automation.TimeAnchor.fixed)
                                Text("Sunrise").tag(Automation.TimeAnchor.sunrise)
                                Text("Sunset").tag(Automation.TimeAnchor.sunset)
                            }
                            .pickerStyle(.segmented)

                            if automation.endAnchor == .fixed {
                                DatePicker("Time", selection: time($automation.end), displayedComponents: .hourAndMinute)
                            } else {
                                offsetRow(anchor: automation.endAnchor, offset: $automation.endOffset, resolved: automation.resolvedEnd())
                            }
                        }
                        if automation.ending == .change { lookLink("Change to", $automation.endLook) }
                    } header: {
                        Text("End")
                    } footer: {
                        if automation.endsNextDay { Text("Ends the next day.") }
                    }

                    Section {
                        Picker("Gradual fade", selection: $automation.fadeMinutes) {
                            Text("Instant").tag(0)
                            Text("5 minutes").tag(5)
                            Text("15 minutes").tag(15)
                            Text("30 minutes").tag(30)
                        }
                    } header: {
                        Text("Transition")
                    } footer: {
                        Text("Gradual fades smoothly ramp brightness and colour when run by your Mac or while Lumi is open.")
                    }

                    if !isNew {
                        Button("Delete automation", role: .destructive) {
                            AutomationStore.shared.delete(automation)
                            dismiss()
                        }
                        .foregroundStyle(DS.Colors.destructive)
                    }
                }
                .listRowBackground(DS.Colors.raised)
            }
            .scrollContentBackground(.hidden)
            .background(DS.Colors.ground.ignoresSafeArea())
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
            .sheet(isPresented: $showsLocation) {
                NavigationStack { LocationSettingsView() }
            }
        }
    }

    private func offsetRow(anchor: Automation.TimeAnchor, offset: Binding<Int>, resolved: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Stepper(value: offset, in: -90...90, step: 5) {
                HStack {
                    Text(offsetLabel(anchor: anchor, offset: offset.wrappedValue))
                    Spacer()
                    Text(Automation.time(resolved))
                        .font(DS.Font.rowMetric(14))
                        .foregroundStyle(DS.Colors.greenLift)
                }
            }
        }
    }

    private func offsetLabel(anchor: Automation.TimeAnchor, offset: Int) -> String {
        let word = anchor == .sunrise ? "sunrise" : "sunset"
        if offset == 0 { return "At \(word)" }
        return offset < 0 ? "\(abs(offset)) min before \(word)" : "\(offset) min after \(word)"
    }

    @ViewBuilder
    private var solarFooter: some View {
        if let loc = solarLocation {
            Text("Calculated offline for \(loc.name). Today’s start: \(Automation.time(automation.resolvedStart())).")
        } else {
            Button("Set your city for accurate sunrise & sunset") { showsLocation = true }
                .font(.footnote)
        }
    }

    private var days: some View {
        HStack(spacing: 6) {
            ForEach(Automation.weekdays, id: \.self) { day in
                let isOn = automation.days.contains(day)
                Button {
                    withAnimation(DS.Motion.standard) {
                        if isOn { automation.days.remove(day) } else { automation.days.insert(day) }
                    }
                } label: {
                    Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day - 1])
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(isOn ? Color.white : DS.Colors.ink)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(isOn ? DS.Colors.green : DS.Colors.well, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }

    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(get: { Automation.date(minutes.wrappedValue) }, set: { minutes.wrappedValue = Automation.minutes($0) })
    }

    private func lookLink(_ title: String, _ look: Binding<Look>) -> some View {
        NavigationLink {
            LookPage(title: title, look: look)
        } label: {
            LabeledContent("Light") {
                HStack(spacing: 8) {
                    Text(look.wrappedValue.name)
                        .font(DS.Font.rowLabel(14))
                    LEDChip(colour: look.wrappedValue.colours[0].color).frame(width: 24, height: 24)
                }
            }
        }
    }
}

extension Look {
    var name: String {
        switch mode {
        case .colour: Swatch.name(for: colour)
        case .effect: effect.name
        case .scene: scene.name
        }
    }
}

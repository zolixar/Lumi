import AppIntents
import SwiftUI

struct SiriHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    sectionCard(
                        eyebrow: "Say “Hey Siri”, then",
                        footer: "Colours: red, orange, yellow, green, turquoise, blue, purple, pink, white and warm white. You can try “Lights” instead of “Lumi”, such as “Lights off”. Say brightness in steps of five, or say “Set Lumi brightness” and give any number."
                    ) {
                        phraseRow("“Lumi on”")
                        divider
                        phraseRow("“Lumi off”")
                        divider
                        phraseRow("“Lumi red”, or any colour below")
                        divider
                        phraseRow("“Set Lumi to 50 percent”")
                        divider
                        phraseRow("“Dim Lumi” or “Lumi brighter”")
                        divider
                        phraseRow("“Lumi Reading mode”, or any of your modes")
                    }

                    sectionCard(
                        eyebrow: "For your Mac",
                        footer: "Lumi must be open on your Mac. Commands also automatically relay over Wi-Fi through your Mac when your iPhone is out of Bluetooth range."
                    ) {
                        phraseRow("“Movie mode on”")
                        divider
                        phraseRow("“Movie mode off”")
                    }

                    sectionCard(
                        eyebrow: "Extra Shortcuts actions",
                        footer: "Available in Apple’s Shortcuts app to combine with Focus modes, Bedtime, NFC tags, or the Action button."
                    ) {
                        actionRow("Start Lumi Sleep Timer", symbol: "moon.zzz.fill")
                        RowDivider(isIndented: true)
                        actionRow("Set Living Light Scene (Candlelight, Aurora, Breathe…)", symbol: "sparkles")
                        RowDivider(isIndented: true)
                        actionRow("Set White Warmth (Kelvin)", symbol: "thermometer.sun.fill")
                        RowDivider(isIndented: true)
                        actionRow("Follow the Sun", symbol: "sun.horizon.fill")
                        RowDivider(isIndented: true)
                        actionRow("Skip Next Lumi Automation", symbol: "forward.end.fill")
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        GroupLabel(title: "If Siri controls other lights instead")
                            .padding(.horizontal, 4)
                        ShortcutsLink()
                            .frame(maxWidth: .infinity)
                        Text("“Lights off” can reach lights in the Home app. In Shortcuts, make a shortcut with Lumi’s Lights Off action and give it a name of its own, such as “Strip off”. Siri runs it when you say that name.")
                            .textRole(.caption)
                            .foregroundStyle(DS.Colors.inkMuted)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(20)
            }
            .onCanvas()
            .navigationTitle("Siri & Shortcuts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func sectionCard<Content: View>(
        eyebrow: String,
        footer: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GroupLabel(title: eyebrow)
                .padding(.horizontal, 4)
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .paperCard(radius: DS.Radius.list)
            Text(footer)
                .textRole(.caption)
                .foregroundStyle(DS.Colors.inkMuted)
                .padding(.horizontal, 4)
        }
    }

    private func phraseRow(_ text: String) -> some View {
        Text(text)
            .textRole(.row)
            .foregroundStyle(DS.Colors.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
    }

    private func actionRow(_ text: String, symbol: String) -> some View {
        HStack(spacing: 12) {
            RowIcon(systemName: symbol)
            Text(text)
                .textRole(.row)
                .foregroundStyle(DS.Colors.ink)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    private var divider: some View {
        RowDivider()
    }
}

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
                        actionRow("Start Lumi Sleep Timer", symbol: "moon.zzz.fill", color: DS.Colors.purple)
                        divider
                        actionRow("Set Living Light Scene (Candlelight, Aurora, Breathe…)", symbol: "sparkles", color: DS.Colors.indigo)
                        divider
                        actionRow("Set White Warmth (Kelvin)", symbol: "thermometer.sun.fill", color: DS.Colors.amber)
                        divider
                        actionRow("Follow the Sun", symbol: "sun.horizon.fill", color: DS.Colors.catOrange)
                        divider
                        actionRow("Skip Next Lumi Automation", symbol: "forward.end.fill", color: DS.Colors.teal)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        DSEyebrow(title: "If Siri controls other lights instead")
                            .padding(.horizontal, 4)
                        ShortcutsLink()
                            .frame(maxWidth: .infinity)
                        Text("“Lights off” can reach lights in the Home app. In Shortcuts, make a shortcut with Lumi’s Lights Off action and give it a name of its own, such as “Strip off”. Siri runs it when you say that name.")
                            .font(.caption)
                            .foregroundStyle(DS.Colors.inkFaint)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(20)
            }
            .background(DS.Colors.ground.ignoresSafeArea())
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
            DSEyebrow(title: eyebrow)
                .padding(.horizontal, 4)
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .topLitCard(radius: DS.Radius.card)
            Text(footer)
                .font(.caption)
                .foregroundStyle(DS.Colors.inkFaint)
                .padding(.horizontal, 4)
        }
    }

    private func phraseRow(_ text: String) -> some View {
        Text(text)
            .font(DS.Font.rowLabel(14.5))
            .foregroundStyle(DS.Colors.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
    }

    private func actionRow(_ text: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 12) {
            TintedIconTile(systemName: symbol, color: color, size: 30, iconSize: 14, cornerRadius: 9)
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(DS.Colors.ink)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    private var divider: some View {
        Rectangle()
            .fill(DS.Colors.hairSoft)
            .frame(height: 1)
            .padding(.leading, 16)
    }
}

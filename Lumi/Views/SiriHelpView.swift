import AppIntents
import SwiftUI

struct SiriHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Group {
                    Section {
                        Text("“Lumi on”")
                        Text("“Lumi off”")
                        Text("“Lumi red”, or any colour below")
                        Text("“Set Lumi to 50 percent”")
                        Text("“Dim Lumi” or “Lumi brighter”")
                        Text("“Lumi Reading mode”, or any of your modes")
                    } header: {
                        Text("Say “Hey Siri”, then")
                    } footer: {
                        Text("Colours: red, orange, yellow, green, turquoise, blue, purple, pink, white and warm white. You can try “Lights” instead of “Lumi”, such as “Lights off”. Say brightness in steps of five, or say “Set Lumi brightness” and give any number.")
                    }
                    Section {
                        Text("“Movie mode on”")
                        Text("“Movie mode off”")
                    } header: {
                        Text("For your Mac")
                    } footer: {
                        Text("Lumi must be open on your Mac. Commands also automatically relay over Wi-Fi through your Mac when your iPhone is out of Bluetooth range.")
                    }
                    Section {
                        Label("Start Lumi Sleep Timer", systemImage: "moon.zzz.fill")
                        Label("Set Living Light Scene (Candlelight, Aurora, Breathe…)", systemImage: "sparkles")
                        Label("Set White Warmth (Kelvin)", systemImage: "thermometer.sun.fill")
                        Label("Follow the Sun", systemImage: "sun.horizon.fill")
                        Label("Skip Next Lumi Automation", systemImage: "forward.end.fill")
                    } header: {
                        Text("Extra Shortcuts actions")
                    } footer: {
                        Text("Available in Apple’s Shortcuts app to combine with Focus modes, Bedtime, NFC tags, or the Action button.")
                    }
                    Section {
                        ShortcutsLink()
                            .frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                    } header: {
                        Text("If Siri controls other lights instead")
                    } footer: {
                        Text("“Lights off” can reach lights in the Home app. In Shortcuts, make a shortcut with Lumi’s Lights Off action and give it a name of its own, such as “Strip off”. Siri runs it when you say that name.")
                    }
                }
                .listRowBackground(Color.panel)
            }
            .scrollContentBackground(.hidden)
            .background(Color.skirting)
            .navigationTitle("Use Siri & Shortcuts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }
}

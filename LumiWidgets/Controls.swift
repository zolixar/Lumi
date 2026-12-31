import AppIntents
import SwiftUI
import WidgetKit

/// Buttons for Control Centre, the Lock Screen and the Action button.
struct LightsControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "control.lights", provider: Provider()) { isOn in
            ControlWidgetToggle("Lights", isOn: isOn, action: SetLightsIntent()) { isOn in
                Label(isOn ? "On" : "Off", systemImage: isOn ? "light.strip.2.fill" : "light.strip.2")
            }
            .tint(DS.Colors.onControlCentre)
        }
        .displayName("Lights")
        .description("Switch your LED strip on or off.")
    }

    private struct Provider: ControlValueProvider {
        let previewValue = true
        func currentValue() async -> Bool { Snapshot.load().isLit }
    }
}

struct MovieControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "control.movie", provider: Provider()) { isOn in
            ControlWidgetToggle("Movie mode", isOn: isOn, action: SetMovieIntent()) { isOn in
                Label(isOn ? "On" : "Off", systemImage: isOn ? "tv.fill" : "tv")
            }
            .tint(DS.Colors.onControlCentre)
        }
        .displayName("Movie mode")
        .description("Make your lights follow the picture on your Mac.")
    }

    private struct Provider: ControlValueProvider {
        let previewValue = true
        func currentValue() async -> Bool { Snapshot.load().isMovieOn }
    }
}

struct SleepTimerControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "control.sleep", provider: Provider()) { active in
            ControlWidgetToggle("Sleep 30m", isOn: active, action: ToggleWidgetSleepTimerIntent()) { isOn in
                Label(isOn ? "Timer on" : "Sleep 30m", systemImage: isOn ? "moon.zzz.fill" : "moon.zzz")
            }
            .tint(DS.Colors.onControlCentre)
        }
        .displayName("Sleep timer (30 min)")
        .description("Gently fade your LED strip off in 30 minutes.")
    }

    private struct Provider: ControlValueProvider {
        let previewValue = false
        func currentValue() async -> Bool {
            if let end = Snapshot.load().sleepTimerEndsAt, end > .now { return true }
            return false
        }
    }
}

struct ModeControlIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Mode"
    @Parameter(title: "Mode") var mode: PresetEntity?
}

struct ModeControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: "control.mode", provider: Provider()) { preset in
            ControlWidgetButton(action: ApplyModeIntent(preset)) {
                Label(preset.name, systemImage: preset.symbol)
            }
        }
        .displayName("Light mode")
        .description("Turn on the mode you choose.")
        .promptsForUserConfiguration()
    }

    private struct Provider: AppIntentControlValueProvider {
        func previewValue(configuration: ModeControlIntent) -> Preset { Preset.builtIns[2] }

        func currentValue(configuration: ModeControlIntent) async -> Preset {
            let presets = Snapshot.load().presets
            return presets.first { $0.id == configuration.mode?.id } ?? presets.first ?? Preset.builtIns[2]
        }
    }
}

import AppIntents

enum LightColour: String, AppEnum {
    case red, orange, yellow, green, turquoise, blue, purple, pink, white, warmWhite

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Colour"
    static let caseDisplayRepresentations: [LightColour: DisplayRepresentation] = [
        .red: "Red", .orange: "Orange", .yellow: "Yellow", .green: "Green", .turquoise: "Turquoise",
        .blue: "Blue", .purple: "Purple", .pink: "Pink", .white: "White", .warmWhite: "Warm white",
    ]

    var rgb: RGB {
        switch self {
        case .red: Swatch.hues[0].rgb
        case .orange: Swatch.hues[1].rgb
        case .yellow: Swatch.hues[2].rgb
        case .green: Swatch.hues[3].rgb
        case .turquoise: Swatch.hues[4].rgb
        case .blue: Swatch.hues[5].rgb
        case .purple: Swatch.hues[6].rgb
        case .pink: Swatch.hues[7].rgb
        case .white: Swatch.white.rgb
        case .warmWhite: Swatch.warmWhite.rgb
        }
    }
}

enum AmbientSceneOption: String, AppEnum {
    case candlelight, fireplace, aurora, oceanDrift, sunsetGlow, breathing

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Living Light Scene"
    static let caseDisplayRepresentations: [AmbientSceneOption: DisplayRepresentation] = [
        .candlelight: "Candlelight",
        .fireplace: "Hearth",
        .aurora: "Aurora",
        .oceanDrift: "Ocean drift",
        .sunsetGlow: "Golden hour",
        .breathing: "Breathe",
    ]

    var scene: AmbientScene {
        AmbientScene(rawValue: rawValue) ?? .candlelight
    }
}

struct LightsOnIntent: AppIntent {
    static let title: LocalizedStringResource = "Lights On"
    static let description = IntentDescription("Turns the LED strip on.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        try await Lights.changeForSiri({ $0.setPower(true) }, relayFallback: .power(true))
        return .result(dialog: "Lights on.")
    }
}

struct LightsOffIntent: AppIntent {
    static let title: LocalizedStringResource = "Lights Off"
    static let description = IntentDescription("Turns the LED strip off.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        try await Lights.changeForSiri({ $0.setPower(false) }, relayFallback: .power(false))
        return .result(dialog: "Lights off.")
    }
}

struct SetColourIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Light Colour"
    static let description = IntentDescription("Turns the LED strip on in the colour you choose.")

    @Parameter(title: "Colour") var colour: LightColour

    static var parameterSummary: some ParameterSummary { Summary("Set the lights to \(\.$colour)") }

    init() {}
    init(colour: LightColour) { self.colour = colour }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        try await Lights.changeForSiri({
            // Siri can't see whether the strip was switched off elsewhere, so always send power on.
            $0.setPower(true)
            $0.setColour(colour.rgb)
        }, relayFallback: .colour(colour.rgb))
        return .result(dialog: "Lights \(colour).")
    }
}

/// Siri phrases can't contain a plain number, only a choice from a fixed list, so these are the levels it can hear.
enum LightLevel: Int, AppEnum {
    case p5 = 5, p10 = 10, p15 = 15, p20 = 20, p25 = 25, p30 = 30, p35 = 35, p40 = 40, p45 = 45, p50 = 50
    case p55 = 55, p60 = 60, p65 = 65, p70 = 70, p75 = 75, p80 = 80, p85 = 85, p90 = 90, p95 = 95, p100 = 100

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Brightness"
    static let caseDisplayRepresentations: [LightLevel: DisplayRepresentation] = [
        .p5: DisplayRepresentation(title: "5 percent", synonyms: ["5%", "5"]),
        .p10: DisplayRepresentation(title: "10 percent", synonyms: ["10%", "10"]),
        .p15: DisplayRepresentation(title: "15 percent", synonyms: ["15%", "15"]),
        .p20: DisplayRepresentation(title: "20 percent", synonyms: ["20%", "20"]),
        .p25: DisplayRepresentation(title: "25 percent", synonyms: ["25%", "25"]),
        .p30: DisplayRepresentation(title: "30 percent", synonyms: ["30%", "30"]),
        .p35: DisplayRepresentation(title: "35 percent", synonyms: ["35%", "35"]),
        .p40: DisplayRepresentation(title: "40 percent", synonyms: ["40%", "40"]),
        .p45: DisplayRepresentation(title: "45 percent", synonyms: ["45%", "45"]),
        .p50: DisplayRepresentation(title: "50 percent", synonyms: ["50%", "50", "half"]),
        .p55: DisplayRepresentation(title: "55 percent", synonyms: ["55%", "55"]),
        .p60: DisplayRepresentation(title: "60 percent", synonyms: ["60%", "60"]),
        .p65: DisplayRepresentation(title: "65 percent", synonyms: ["65%", "65"]),
        .p70: DisplayRepresentation(title: "70 percent", synonyms: ["70%", "70"]),
        .p75: DisplayRepresentation(title: "75 percent", synonyms: ["75%", "75"]),
        .p80: DisplayRepresentation(title: "80 percent", synonyms: ["80%", "80"]),
        .p85: DisplayRepresentation(title: "85 percent", synonyms: ["85%", "85"]),
        .p90: DisplayRepresentation(title: "90 percent", synonyms: ["90%", "90"]),
        .p95: DisplayRepresentation(title: "95 percent", synonyms: ["95%", "95"]),
        .p100: DisplayRepresentation(title: "100 percent", synonyms: ["100%", "100", "full", "maximum"]),
    ]
}

struct SetBrightnessIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Light Brightness"
    static let description = IntentDescription("Sets how bright the LED strip is, from 1 to 100 percent.")

    @Parameter(title: "Brightness", inclusiveRange: (1, 100))
    var percent: Int?

    /// Filled in by a Siri phrase such as "Set Lumi to 50 percent".
    @Parameter(title: "Spoken brightness") var level: LightLevel?

    static var parameterSummary: some ParameterSummary { Summary("Set the lights to \(\.$percent) percent") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let percent = level?.rawValue ?? percent else {
            throw $percent.needsValueError("How bright, from 1 to 100?")
        }
        try await Lights.changeForSiri({
            $0.setPower(true)
            $0.setBrightness(percent)
        }, relayFallback: .brightness(percent))
        return .result(dialog: "Lights at \(percent) percent.")
    }
}

struct BrighterIntent: AppIntent {
    static let title: LocalizedStringResource = "Brighter Lights"
    static let description = IntentDescription("Makes the LED strip a step brighter.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let percent = min(StripController.shared.light.brightness + 25, 100)
        try await Lights.changeForSiri({
            $0.setPower(true)
            $0.setBrightness(percent)
        }, relayFallback: .brightness(percent))
        return .result(dialog: "Lights at \(percent) percent.")
    }
}

struct DimmerIntent: AppIntent {
    static let title: LocalizedStringResource = "Dimmer Lights"
    static let description = IntentDescription("Makes the LED strip a step dimmer.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let current = StripController.shared.light.brightness
        let percent = current > 5 ? max(current - 25, 5) : 1
        try await Lights.changeForSiri({
            $0.setPower(true)
            $0.setBrightness(percent)
        }, relayFallback: .brightness(percent))
        return .result(dialog: "Lights at \(percent) percent.")
    }
}

struct MovieModeOnIntent: AppIntent {
    static let title: LocalizedStringResource = "Movie Mode On"
    static let description = IntentDescription("Makes the LED strip follow the picture on your Mac’s screen.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        defer { Lights.letGoIfInBackground() }
        try await MacLink.shared.startMovie(patient: false)
        return .result(dialog: "Movie mode on.")
    }
}

struct MovieModeOffIntent: AppIntent {
    static let title: LocalizedStringResource = "Movie Mode Off"
    static let description = IntentDescription("Stops following the Mac’s screen and gives the LED strip back to your iPhone.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        defer { Lights.letGoIfInBackground() }
        try await MacLink.shared.stopMovie()
        return .result(dialog: "Movie mode off.")
    }
}

struct SetModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Light Mode"
    static let description = IntentDescription("Turns the LED strip on in one of your modes.")

    @Parameter(title: "Mode") var mode: PresetEntity

    static var parameterSummary: some ParameterSummary { Summary("Set the lights to \(\.$mode)") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let preset = PresetStore.shared.presets.first(where: { $0.id == mode.id }) else {
            throw $mode.needsValueError("Which mode?")
        }
        try await Lights.changeForSiri({ $0.apply(preset.look) }, relayFallback: .look(preset.look))
        return .result(dialog: "\(preset.name) mode.")
    }
}

/// For a time-of-day automation in Shortcuts, which can run when neither app is open.
struct RunAutomationsIntent: AppIntent {
    static let title: LocalizedStringResource = "Run Lumi Automations"
    static let description = IntentDescription("Sets the lights to whatever your automations in Lumi call for right now.")

    @MainActor func perform() async throws -> some IntentResult {
        // Shortcuts can run a moment early, so look slightly ahead.
        if let event = AutomationStore.shared.automations.lastEvent(through: .now + 90) {
            let fallback: RelayLightCommand = event.look.map { .look($0) } ?? .power(false)
            try await Lights.changeForSiri({ event.apply(to: $0) }, relayFallback: fallback)
        }
        return .result()
    }
}

// MARK: Additional Shortcuts App Intents (available in Apple Shortcuts without consuming the 10 Siri phrase slots)

struct SleepTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Lumi Sleep Timer"
    static let description = IntentDescription("Gently fades the LED strip off after the number of minutes you choose.")

    @Parameter(title: "Minutes", default: 30, inclusiveRange: (1, 180))
    var minutes: Int

    static var parameterSummary: some ParameterSummary { Summary("Fade Lumi off in \(\.$minutes) minutes") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        try await Lights.startSleepTimerForIntent(minutes: minutes)
        return .result(dialog: "Fading lights off in \(minutes) minutes.")
    }
}

struct SetSceneIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Living Light Scene"
    static let description = IntentDescription("Starts an organic animated lighting scene like Candlelight or Aurora.")

    @Parameter(title: "Scene") var scene: AmbientSceneOption

    static var parameterSummary: some ParameterSummary { Summary("Start \(\.$scene) living light") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let chosen = scene.scene
        try await Lights.changeForSiri({ $0.setScene(chosen) }, relayFallback: .scene(chosen))
        return .result(dialog: "\(chosen.name) started.")
    }
}

struct SetWhiteTemperatureIntent: AppIntent {
    static let title: LocalizedStringResource = "Set White Warmth"
    static let description = IntentDescription("Sets the LED strip to a white colour temperature from 1800K candlelight to 8500K cool ice.")

    @Parameter(title: "Kelvin", default: 3200, inclusiveRange: (1800, 8500))
    var kelvin: Int

    static var parameterSummary: some ParameterSummary { Summary("Set lights to \(\.$kelvin)K white") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let rgb = RGB(kelvin: Double(kelvin))
        try await Lights.changeForSiri({
            $0.setPower(true)
            $0.setColour(rgb)
        }, relayFallback: .colour(rgb))
        return .result(dialog: "Lights set to \(kelvin) Kelvin.")
    }
}

struct FollowTheSunIntent: AppIntent {
    static let title: LocalizedStringResource = "Follow the Sun"
    static let description = IntentDescription("Sets the LED strip to match the natural colour temperature of daylight right now.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let reading = CircadianLighting.reading()
        try await Lights.changeForSiri({ $0.apply(reading.look) }, relayFallback: .look(reading.look))
        return .result(dialog: "\(reading.phase) light, \(reading.kelvin) Kelvin.")
    }
}

struct SkipNextAutomationIntent: AppIntent {
    static let title: LocalizedStringResource = "Skip Next Lumi Automation"
    static let description = IntentDescription("Skips the very next scheduled lighting change once.")

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        AutomationStore.shared.skipNext()
        WidgetBridge.publish()
        return .result(dialog: "Skipped the next automation.")
    }
}

/// iOS allows ten of these at most, and all ten are in use. Every phrase must contain the app's name. Info.plist adds "Lights" as a second name,
/// so "Lights on" and "Lights red" match these too, and "Movie" as a third, so "Movie mode on" does.
struct LumiShortcuts: AppShortcutsProvider {
    static let shortcutTileColor = ShortcutTileColor.navy

    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LightsOnIntent(),
                    phrases: ["\(.applicationName) on", "Turn on \(.applicationName)", "Turn \(.applicationName) on"],
                    shortTitle: "Lights On", systemImageName: "lightbulb.fill")
        AppShortcut(intent: LightsOffIntent(),
                    phrases: ["\(.applicationName) off", "Turn off \(.applicationName)", "Turn \(.applicationName) off"],
                    shortTitle: "Lights Off", systemImageName: "lightbulb.slash")
        AppShortcut(intent: SetColourIntent(),
                    phrases: ["\(.applicationName) \(\.$colour)", "Set \(.applicationName) to \(\.$colour)",
                              "Turn \(.applicationName) \(\.$colour)", "Change \(.applicationName) colour"],
                    shortTitle: "Set Colour", systemImageName: "paintpalette.fill")
        AppShortcut(intent: SetBrightnessIntent(),
                    phrases: ["Set \(.applicationName) to \(\.$level)", "Set \(.applicationName) brightness to \(\.$level)",
                              "Change \(.applicationName) brightness to \(\.$level)", "Dim \(.applicationName) to \(\.$level)",
                              "\(.applicationName) brightness \(\.$level)", "\(.applicationName) \(\.$level)",
                              "Set \(.applicationName) brightness", "Change \(.applicationName) brightness"],
                    shortTitle: "Set Brightness", systemImageName: "sun.max.fill")
        AppShortcut(intent: BrighterIntent(),
                    phrases: ["\(.applicationName) brighter", "Make \(.applicationName) brighter", "Brighten \(.applicationName)",
                              "Turn up \(.applicationName) brightness"],
                    shortTitle: "Brighter", systemImageName: "sun.max")
        AppShortcut(intent: DimmerIntent(),
                    phrases: ["\(.applicationName) dimmer", "Make \(.applicationName) dimmer", "Dim \(.applicationName)",
                              "Turn down \(.applicationName) brightness"],
                    shortTitle: "Dimmer", systemImageName: "sun.min")
        AppShortcut(intent: MovieModeOnIntent(),
                    phrases: ["\(.applicationName) mode on", "Turn on \(.applicationName) mode", "Turn \(.applicationName) mode on",
                              "Start \(.applicationName) mode", "\(.applicationName) movie mode on",
                              "Turn on movie mode with \(.applicationName)"],
                    shortTitle: "Movie Mode On", systemImageName: "tv.fill")
        AppShortcut(intent: MovieModeOffIntent(),
                    phrases: ["\(.applicationName) mode off", "Turn off \(.applicationName) mode", "Turn \(.applicationName) mode off",
                              "Stop \(.applicationName) mode", "\(.applicationName) movie mode off",
                              "Turn off movie mode with \(.applicationName)"],
                    shortTitle: "Movie Mode Off", systemImageName: "tv")
        AppShortcut(intent: SetModeIntent(),
                    phrases: ["\(.applicationName) \(\.$mode) mode", "Set \(.applicationName) to \(\.$mode) mode",
                              "Turn on \(\.$mode) mode with \(.applicationName)"],
                    shortTitle: "Set Mode", systemImageName: "square.grid.2x2.fill")
        AppShortcut(intent: RunAutomationsIntent(),
                    phrases: ["Run \(.applicationName) automations"],
                    shortTitle: "Run Automations", systemImageName: "clock.fill")
    }
}

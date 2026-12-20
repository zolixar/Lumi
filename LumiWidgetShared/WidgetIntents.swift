import AppIntents

// Actions behind the widgets, Live Activities, and Control Centre buttons. They need Bluetooth, so they always run
// in the app, which iOS starts in the background. The widget only needs to know they exist.
//
// `allowedExecutionTargets` and `isDiscoverable` must be written out in each type. Xcode reads them from the
// source at build time and ignores defaults inherited from a protocol.

struct SetLightsIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Turn Lights On or Off"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "On") var value: Bool

    init() {}
    /// Control Centre fills in the value itself. A widget's button doesn't, so it must say what to change to.
    init(_ value: Bool) { self.value = value }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        try await Lights.changeForSiri { $0.setPower(value) }
        #endif
        return .result()
    }
}

struct SetMovieIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Turn Movie Mode On or Off"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "On") var value: Bool

    init() {}
    init(_ value: Bool) { self.value = value }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        defer { Lights.letGoIfInBackground() }
        if value { try await MacLink.shared.startMovie(patient: false) } else { try await MacLink.shared.stopMovie() }
        #endif
        return .result()
    }
}

struct ApplyModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Turn On a Mode"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "Mode") var mode: PresetEntity?

    init() {}
    init(_ preset: Preset?) { mode = preset.map(PresetEntity.init) }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        if let preset = PresetStore.shared.presets.first(where: { $0.id == mode?.id }) {
            try await Lights.changeForSiri { $0.apply(preset.look) }
        }
        #endif
        return .result()
    }
}

struct SetSwatchIntent: AppIntent {
    static let title: LocalizedStringResource = "Set a Colour"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "Red") var red: Int
    @Parameter(title: "Green") var green: Int
    @Parameter(title: "Blue") var blue: Int

    init() {}
    init(_ rgb: RGB) {
        red = Int(rgb.red)
        green = Int(rgb.green)
        blue = Int(rgb.blue)
    }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        let colour = RGB(UInt8(clamping: red), UInt8(clamping: green), UInt8(clamping: blue))
        try await Lights.changeForSiri { $0.setColour(colour) }
        #endif
        return .result()
    }
}

struct SetLevelIntent: AppIntent {
    static let title: LocalizedStringResource = "Set a Brightness Level"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "Brightness") var percent: Int

    init() {}
    init(_ percent: Int) { self.percent = percent }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        try await Lights.changeForSiri { $0.setBrightness(percent) }
        #endif
        return .result()
    }
}

struct SetEffectIntent: AppIntent {
    static let title: LocalizedStringResource = "Turn On an Effect"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "Effect") var effect: EffectEntity?

    init() {}
    init(_ effect: StripEffect) { self.effect = EffectEntity(effect) }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        if let effect { try await Lights.changeForSiri { $0.setEffect(.with(code: UInt8(clamping: effect.id))) } }
        #endif
        return .result()
    }
}

struct ToggleWidgetSleepTimerIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Toggle Sleep Timer"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "On") var value: Bool

    init() {}
    init(_ value: Bool) { self.value = value }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        if value {
            try await Lights.startSleepTimerForIntent(minutes: 30)
        } else {
            Lights.cancelSleepTimer()
            WidgetBridge.publish()
        }
        #endif
        return .result()
    }
}

struct StartWidgetSleepTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Sleep Timer"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @Parameter(title: "Minutes") var minutes: Int

    init() { minutes = 30 }
    init(minutes: Int) { self.minutes = minutes }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        try await Lights.startSleepTimerForIntent(minutes: minutes)
        #endif
        return .result()
    }
}

struct CancelWidgetSleepTimerIntent: AppIntent {
    static let title: LocalizedStringResource = "Cancel Sleep Timer"
    static let isDiscoverable = false
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @MainActor func perform() async throws -> some IntentResult {
        #if !LUMI_WIDGET
        Lights.cancelSleepTimer()
        WidgetBridge.publish()
        #endif
        return .result()
    }
}

struct EffectEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Effect"
    static let defaultQuery = EffectQuery()

    /// The effect's code.
    let id: Int
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ effect: StripEffect) {
        id = Int(effect.code)
        name = effect.name
    }
}

struct EffectQuery: EntityQuery {
    func entities(for identifiers: [Int]) async throws -> [EffectEntity] {
        StripEffect.all.filter { identifiers.contains(Int($0.code)) }.map(EffectEntity.init)
    }

    func suggestedEntities() async throws -> [EffectEntity] { StripEffect.all.map(EffectEntity.init) }
}

struct PresetEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Mode"
    static let defaultQuery = PresetQuery()

    let id: UUID
    let name: String
    let symbol: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }

    init(_ preset: Preset) {
        id = preset.id
        name = preset.name
        symbol = preset.symbol
    }
}

struct PresetQuery: EntityQuery {
    @MainActor private var presets: [Preset] {
        #if LUMI_WIDGET
        Snapshot.load().presets
        #else
        PresetStore.shared.presets
        #endif
    }

    @MainActor func entities(for identifiers: [UUID]) async throws -> [PresetEntity] {
        presets.filter { identifiers.contains($0.id) }.map(PresetEntity.init)
    }

    @MainActor func suggestedEntities() async throws -> [PresetEntity] {
        presets.map(PresetEntity.init)
    }
}

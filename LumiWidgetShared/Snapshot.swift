import Foundation

/// What the widgets need to know. The app writes it; the widgets, which are a separate process, only read it.
struct Snapshot: Codable, Equatable, Sendable {
    struct Problem: Codable, Equatable, Sendable {
        var text: String
        var date: Date
        /// Widgets can't show alerts, so a problem takes the place of the status for a moment.
        var ends: Date { date + 20 }
    }

    var light = LightState()
    var isMovieOn = false
    var presets = Preset.builtIns
    var problem: Problem?
    /// Optional, so a snapshot saved by an older version still loads.
    var automations: [Automation]?
    var sleepTimerEndsAt: Date?
    var macLiveColour: RGB?

    private static let key = "snapshot"
    private static var defaults: UserDefaults? { LumiConfiguration.sharedDefaults }

    static func load() -> Snapshot {
        AccentSetting.shared.refresh()
        return stored
    }

    private static var stored: Snapshot {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } ?? Snapshot()
    }

    func save() {
        Self.defaults?.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    var isLit: Bool { light.isOn || isMovieOn }

    func isOn(_ preset: Preset) -> Bool {
        light.isOn && !isMovieOn && preset.look.matches(light.look)
    }

    var title: String {
        if isMovieOn { return "Movie mode" }
        guard light.isOn else { return "Off" }
        return name(of: light.look)
    }

    /// A dimmed mode keeps its name, unless its colour has one of its own.
    func name(of look: Look) -> String {
        if let preset = presets.first(where: { $0.look.matches(look) }) { return preset.name }
        if look.mode == .effect { return look.effect.name }
        if look.mode == .scene { return look.scene.name }
        if let swatch = Swatch.grid.joined().first(where: { $0.rgb == look.colour }) { return swatch.name }
        return presets.first { $0.look.mode == .colour && $0.look.colour == look.colour }?.name ?? "Custom colour"
    }
}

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
    var quickColours: [RGB]? = nil

    var quickSwatches: [Swatch] {
        if let quickColours, !quickColours.isEmpty {
            return quickColours.map { Swatch(name: Swatch.name(for: $0), rgb: $0) }
        }
        return Swatch.hues
    }

    private static let key = "snapshot"
    private static var defaults: UserDefaults? { LumiConfiguration.sharedDefaults }

    static func load() -> Snapshot {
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

    func name(of look: Look) -> String { look.name(in: presets) }
}

import Foundation
import Observation

@MainActor @Observable
final class PresetStore {
    static let shared = PresetStore()

    private(set) var presets: [Preset] {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(presets), forKey: "presets")
            LumiShortcuts.updateAppShortcutParameters()
            if MacLink.shared.isPaired { Task { await MacLink.shared.syncPresetsQuietly() } }
        }
    }

    private init() {
        presets = UserDefaults.standard.data(forKey: "presets")
            .flatMap { try? JSONDecoder().decode([Preset].self, from: $0) } ?? Preset.builtIns
    }

    func save(_ preset: Preset) {
        if let index = presets.firstIndex(where: { $0.id == preset.id }) {
            presets[index] = preset
        } else {
            presets.append(preset)
        }
    }

    func delete(_ preset: Preset) { presets.removeAll { $0.id == preset.id } }

    func duplicate(_ preset: Preset) {
        var copy = preset
        copy.id = UUID()
        copy.name = "\(preset.name) copy"
        if let index = presets.firstIndex(where: { $0.id == preset.id }) {
            presets.insert(copy, at: index + 1)
        } else {
            presets.append(copy)
        }
    }

    func move(from source: UUID, to destination: UUID) {
        guard source != destination,
              let fromIndex = presets.firstIndex(where: { $0.id == source }),
              let toIndex = presets.firstIndex(where: { $0.id == destination }) else { return }
        let moved = presets.remove(at: fromIndex)
        presets.insert(moved, at: toIndex)
    }

    func move(_ preset: Preset, offset: Int) {
        guard let index = presets.firstIndex(where: { $0.id == preset.id }) else { return }
        let target = index + offset
        guard target >= 0, target < presets.count else { return }
        let moved = presets.remove(at: index)
        presets.insert(moved, at: target)
    }

    func replaceAll(_ newPresets: [Preset]) {
        guard !newPresets.isEmpty else { return }
        presets = newPresets
    }

    var isMissingBuiltIns: Bool { !Preset.builtIns.allSatisfy(presets.contains) }

    /// Puts the original modes back as they were and keeps the ones people made.
    func restoreBuiltIns() {
        let own = presets.filter { preset in !Preset.builtIns.contains { $0.id == preset.id } }
        presets = Preset.builtIns + own
    }
}

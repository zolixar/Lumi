import Foundation
import Observation

/// User-customisable Quick Colours shown on the iPhone Home screen, Mac popover, and Remote widget.
@MainActor @Observable
final class QuickColourStore {
    static let shared = QuickColourStore()

    static let minCount = 2
    static let maxCount = 8

    /// Matches Lumi's original 7 vivid hues + pure white quick bar.
    static let defaults: [RGB] = [
        Swatch.hues[0].rgb,
        Swatch.hues[1].rgb,
        Swatch.hues[2].rgb,
        Swatch.hues[3].rgb,
        Swatch.hues[4].rgb,
        Swatch.hues[5].rgb,
        Swatch.hues[6].rgb,
        Swatch.white.rgb,
    ]

    private static let storageKey = "quickColours"
    @ObservationIgnored private let defaultsStore: UserDefaults

    private(set) var colours: [RGB] {
        didSet { persist() }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaultsStore = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([RGB].self, from: data),
           !decoded.isEmpty {
            self.colours = Self.normalized(decoded)
        } else {
            self.colours = Self.defaults
        }
    }

    var swatches: [Swatch] {
        colours.map { Swatch(name: Swatch.name(for: $0), rgb: $0) }
    }

    var isDefault: Bool { colours == Self.defaults }
    var canAdd: Bool { colours.count < Self.maxCount }
    var canRemove: Bool { colours.count > Self.minCount }

    func set(_ colour: RGB, at index: Int) {
        guard colours.indices.contains(index) else { return }
        colours[index] = colour
    }

    /// Appends a colour (up to `maxCount`) and returns its new index, or nil if already full.
    @discardableResult
    func append(_ colour: RGB) -> Int? {
        guard canAdd else { return nil }
        colours.append(colour)
        return colours.count - 1
    }

    /// Removes the colour at `index` if above `minCount`, returning the clamped index to keep selected.
    @discardableResult
    func remove(at index: Int) -> Int {
        guard canRemove, colours.indices.contains(index) else { return min(max(index, 0), max(colours.count - 1, 0)) }
        colours.remove(at: index)
        return min(index, colours.count - 1)
    }

    /// Shifts a slot left (`offset: -1`) or right (`offset: 1`), returning its resulting index.
    @discardableResult
    func move(index: Int, offset: Int) -> Int {
        let target = index + offset
        guard colours.indices.contains(index), colours.indices.contains(target), index != target else { return index }
        let moved = colours.remove(at: index)
        colours.insert(moved, at: target)
        return target
    }

    func replaceAll(_ list: [RGB]) {
        colours = Self.normalized(list)
    }

    func resetToDefaults() {
        colours = Self.defaults
    }

    /// Picks a sensible suggested colour not already in the quick bar when adding a new slot.
    func suggestedNextColour() -> RGB {
        let candidates = [Swatch.warmWhite.rgb, Swatch.hues[7].rgb, Swatch.softWhite.rgb]
            + Self.defaults
            + Swatch.grid.joined().map(\.rgb)
        return candidates.first { !colours.contains($0) } ?? Swatch.warmWhite.rgb
    }

    static func normalized(_ list: [RGB]) -> [RGB] {
        guard !list.isEmpty else { return defaults }
        var result = Array(list.prefix(maxCount))
        if result.count < minCount {
            for fallback in defaults where result.count < minCount {
                if !result.contains(fallback) {
                    result.append(fallback)
                }
            }
            while result.count < minCount {
                result.append(defaults[result.count % defaults.count])
            }
        }
        return result
    }

    private func persist() {
        defaultsStore.set(try? JSONEncoder().encode(colours), forKey: Self.storageKey)
    }
}

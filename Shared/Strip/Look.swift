import Foundation

/// A complete setting for the strip: a colour with its brightness, a built-in effect, or an organic scene.
struct Look: Codable, Hashable, Sendable {
    var mode = LightState.Mode.colour
    var colour = RGB(255, 222, 170)
    var brightness = 100
    var effectCode: UInt8 = 0x8a
    var effectSpeed = 50
    var scene = AmbientScene.candlelight

    init(mode: LightState.Mode = .colour, colour: RGB = RGB(255, 222, 170), brightness: Int = 100,
         effectCode: UInt8 = 0x8a, effectSpeed: Int = 50, scene: AmbientScene = .candlelight) {
        self.mode = mode
        self.colour = colour
        self.brightness = brightness
        self.effectCode = effectCode
        self.effectSpeed = effectSpeed
        self.scene = scene
    }

    private enum CodingKeys: String, CodingKey {
        case mode, colour, brightness, effectCode, effectSpeed, scene
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = try c.decodeIfPresent(LightState.Mode.self, forKey: .mode) ?? .colour
        colour = try c.decodeIfPresent(RGB.self, forKey: .colour) ?? RGB(255, 222, 170)
        brightness = try c.decodeIfPresent(Int.self, forKey: .brightness) ?? 100
        effectCode = try c.decodeIfPresent(UInt8.self, forKey: .effectCode) ?? 0x8a
        effectSpeed = try c.decodeIfPresent(Int.self, forKey: .effectSpeed) ?? 50
        scene = try c.decodeIfPresent(AmbientScene.self, forKey: .scene) ?? .candlelight
    }

    static func colour(_ colour: RGB, brightness: Int = 100) -> Look {
        Look(mode: .colour, colour: colour, brightness: brightness)
    }

    static func effect(_ code: UInt8, speed: Int = 50, brightness: Int = 100) -> Look {
        Look(mode: .effect, brightness: brightness, effectCode: code, effectSpeed: speed)
    }

    static func scene(_ scene: AmbientScene, speed: Int = 50, brightness: Int = 85) -> Look {
        Look(mode: .scene, colour: scene.colours[0], brightness: brightness, effectSpeed: speed, scene: scene)
    }

    var effect: StripEffect { .with(code: effectCode) }

    var colours: [RGB] {
        switch mode {
        case .colour: [colour]
        case .effect: effect.colours
        case .scene: scene.colours
        }
    }

    /// True if both put the same light on the strip, ignoring settings the current mode doesn't use.
    func matches(_ other: Look) -> Bool {
        guard mode == other.mode else { return false }
        return switch mode {
        case .colour: colour == other.colour && brightness == other.brightness
        case .effect: effectCode == other.effectCode && effectSpeed == other.effectSpeed && brightness == other.brightness
        case .scene: scene == other.scene && effectSpeed == other.effectSpeed && brightness == other.brightness
        }
    }
}

extension Look {
    /// What to call this light: the mode it is, its effect or scene, its colour, or the mode with the same colour at another brightness.
    func name(in presets: [Preset]) -> String {
        if let preset = presets.first(where: { $0.look.matches(self) }) { return preset.name }
        switch mode {
        case .effect: return effect.name
        case .scene: return scene.name
        case .colour:
            if let swatch = Swatch.grid.joined().first(where: { $0.rgb == colour }) { return swatch.name }
            return presets.first { $0.look.mode == .colour && $0.look.colour == colour }?.name ?? Swatch.customName
        }
    }
}

extension LightState {
    var look: Look {
        get { Look(mode: mode, colour: colour, brightness: brightness, effectCode: effectCode, effectSpeed: effectSpeed, scene: scene) }
        set {
            mode = newValue.mode
            colour = newValue.colour
            brightness = newValue.brightness
            effectCode = newValue.effectCode
            effectSpeed = newValue.effectSpeed
            scene = newValue.scene
        }
    }
}

import Foundation

/// What Lumi last told the strip. The strip never reports its own state back.
struct LightState: Codable, Equatable, Sendable {
    enum Mode: String, Codable, Sendable { case colour, effect, scene }

    var isOn = false
    var mode = Mode.colour
    var colour = RGB(255, 0, 0)
    var brightness = 100
    var effectCode: UInt8 = 0x8a
    var effectSpeed = 50
    var scene = AmbientScene.candlelight

    var effect: StripEffect { .with(code: effectCode) }

    init(isOn: Bool = false, mode: Mode = .colour, colour: RGB = RGB(255, 0, 0), brightness: Int = 100,
         effectCode: UInt8 = 0x8a, effectSpeed: Int = 50, scene: AmbientScene = .candlelight) {
        self.isOn = isOn
        self.mode = mode
        self.colour = colour
        self.brightness = brightness
        self.effectCode = effectCode
        self.effectSpeed = effectSpeed
        self.scene = scene
    }

    private enum CodingKeys: String, CodingKey {
        case isOn, mode, colour, brightness, effectCode, effectSpeed, scene
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? false
        mode = try c.decodeIfPresent(Mode.self, forKey: .mode) ?? .colour
        colour = try c.decodeIfPresent(RGB.self, forKey: .colour) ?? RGB(255, 0, 0)
        brightness = try c.decodeIfPresent(Int.self, forKey: .brightness) ?? 100
        effectCode = try c.decodeIfPresent(UInt8.self, forKey: .effectCode) ?? 0x8a
        effectSpeed = try c.decodeIfPresent(Int.self, forKey: .effectSpeed) ?? 50
        scene = try c.decodeIfPresent(AmbientScene.self, forKey: .scene) ?? .candlelight
    }

    private static let key = "lightState"

    static func load(from defaults: UserDefaults = .standard) -> LightState {
        guard let data = defaults.data(forKey: key),
              let state = try? JSONDecoder().decode(LightState.self, from: data) else { return LightState() }
        return state
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}

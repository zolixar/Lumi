import Foundation

/// Per-channel white-balance gains for compensating colour casts on 5050 RGB strips.
struct RGBCalibration: Codable, Equatable, Hashable, Sendable {
    var red: Double = 1.0
    var green: Double = 1.0
    var blue: Double = 1.0

    static let identity = RGBCalibration()

    var isIdentity: Bool {
        abs(red - 1) < 0.005 && abs(green - 1) < 0.005 && abs(blue - 1) < 0.005
    }

    func apply(to rgb: RGB) -> RGB {
        guard !isIdentity else { return rgb }
        func scale(_ value: UInt8, _ gain: Double) -> UInt8 {
            UInt8((Double(value) * min(max(gain, 0.3), 1.0)).rounded())
        }
        return RGB(scale(rgb.red, red), scale(rgb.green, green), scale(rgb.blue, blue))
    }

    private static let key = "rgbCalibration"

    static func load(from defaults: UserDefaults = .standard) -> RGBCalibration {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(RGBCalibration.self, from: data) else { return .identity }
        return value
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}

extension RGB {
    /// The strip overemphasizes green in vivid orange and yellow. Apply only at
    /// the BLE boundary so previews, saved looks and relay requests keep their RGB.
    var correctedForStrip: RGB {
        guard red > blue, green > blue else { return self }
        let r = Double(red - blue), g = Double(green - blue)
        let hue = r >= g ? 60 * g / r : 120 - 60 * r / g
        guard hue > 10, hue < 75 else { return self }

        // Fade in from red and out toward green to keep transitions continuous.
        // Limit the trim to the most saturated 15% so warm whites stay intact.
        let hueWeight = min(1, (hue - 10) / 16, (75 - hue) / 15)
        // Trim another 12 green steps from the 48° Yellow swatch through 60°
        // RGB yellow. Fade over 8° on either side, leaving orange unchanged.
        let yellowWeight = max(0, min(1, (hue - 40) / 8, (68 - hue) / 8))
        let peak = Double(max(red, green))
        let vividness = max(0, 1 - Double(blue) / (0.15 * peak))
        let trim = (0.125 * hueWeight + (12.0 / 255) * yellowWeight) * peak * vividness
        return RGB(red, UInt8((Double(green) - trim).rounded()), blue)
    }

    /// Converts a colour temperature in Kelvin (1800K candlelight to 9000K cool ice) to an sRGB value.
    init(kelvin: Double) {
        let clamped = min(max(kelvin, 1500), 10000) / 100.0
        let r: Double
        let g: Double
        let b: Double

        if clamped <= 66 {
            r = 255
            g = 99.4708025861 * log(clamped) - 161.1195681661
            if clamped <= 19 {
                b = 0
            } else {
                b = 138.5177312231 * log(clamped - 10) - 305.0447927307
            }
        } else {
            r = 329.698727446 * pow(clamped - 60, -0.1332047592)
            g = 288.1221695283 * pow(clamped - 60, -0.0755148492)
            b = 255
        }

        func byte(_ v: Double) -> UInt8 { UInt8(min(max(v, 0), 255).rounded()) }
        self.init(byte(r), byte(g), byte(b))
    }

    static let kelvinRange: ClosedRange<Double> = 1800...8500

    private static let whites: [(kelvin: Double, rgb: RGB)] = stride(from: kelvinRange.lowerBound, through: kelvinRange.upperBound, by: 50)
        .map { ($0, RGB(kelvin: $0)) }

    /// The colour temperature closest to this colour, or nil if it isn't a white, such as a vivid red.
    var approximateKelvin: Double? {
        let peak = Double(max(red, green, blue))
        guard peak > 0 else { return nil }
        // Dimmed white is still white.
        let r = Double(red) / peak * 255, g = Double(green) / peak * 255, b = Double(blue) / peak * 255
        // Candlelight is the deepest white. Orange and red have less green than that.
        guard g >= 112 else { return nil }
        func distance(_ white: RGB) -> Double {
            let dr = r - Double(white.red), dg = g - Double(white.green), db = b - Double(white.blue)
            return (dr * dr + dg * dg + db * db).squareRoot()
        }
        guard let nearest = Self.whites.min(by: { distance($0.rgb) < distance($1.rgb) }) else { return nil }
        // Icy whites run past the cool end of the scale, so they may lie further from it.
        let isIcy = b >= g && g >= r
        return distance(nearest.rgb) <= (isIcy ? 66 : 40) ? nearest.kelvin : nil
    }

    /// Linearly blends between two colours in sRGB space.
    func blended(with other: RGB, t: Double) -> RGB {
        let u = min(max(t, 0), 1)
        func mix(_ a: UInt8, _ b: UInt8) -> UInt8 {
            UInt8((Double(a) * (1 - u) + Double(b) * u).rounded())
        }
        return RGB(mix(red, other.red), mix(green, other.green), mix(blue, other.blue))
    }

    var hexString: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    /// Approximate brightness perception (0...1), useful for contrast decisions.
    var perceivedLuminance: Double {
        (0.299 * Double(red) + 0.587 * Double(green) + 0.114 * Double(blue)) / 255.0
    }
}

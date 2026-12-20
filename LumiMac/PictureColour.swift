import Foundation

/// A colour in linear light, 0...1 per channel. LEDs dim linearly, unlike sRGB pixel values.
struct LinearColour: Equatable, Sendable {
    var red = 0.0
    var green = 0.0
    var blue = 0.0

    static let black = LinearColour()

    var peak: Double { max(red, green, blue) }

    var rgb: RGB {
        func byte(_ value: Double) -> UInt8 { UInt8((min(max(value, 0), 1) * 255).rounded()) }
        return RGB(byte(red), byte(green), byte(blue))
    }

    /// Deepens pale colours toward their own hue, keeping the level. `intensity` is 0...1, where 0 changes nothing.
    /// True greys have no hue and stay as they are, and near-greys move less, so noise can't cause flicker.
    func deepened(_ intensity: Double) -> LinearColour {
        let saturation = peak > 0 ? 1 - min(red, green, blue) / peak : 0
        guard saturation > 0 else { return self }
        let stretch = (1 - pow(1 - saturation, 1 + 4 * intensity)) / saturation
        func deepen(_ channel: Double) -> Double { max(0, peak - (peak - channel) * stretch) }
        return LinearColour(red: deepen(red), green: deepen(green), blue: deepen(blue))
    }

    /// Ensures dark scenes keep a subtle neutral/warm bias glow (`floor` in 0...0.25) to reduce eye strain.
    func withBiasFloor(_ floor: Double) -> LinearColour {
        guard floor > 0 else { return self }
        if peak < 0.001 {
            // Subtle warm D65-ish glow on pure black frames when user prefers non-zero floor.
            return LinearColour(red: floor, green: floor * 0.85, blue: floor * 0.65)
        }
        guard peak < floor else { return self }
        let scale = floor / peak
        return LinearColour(red: red * scale, green: green * scale, blue: blue * scale)
    }

    /// Euclidean distance in linear RGB space (0...1.73), used for scene-cut detection.
    func distance(to other: LinearColour) -> Double {
        let dr = red - other.red, dg = green - other.green, db = blue - other.blue
        return sqrt(dr * dr + dg * dg + db * db)
    }

    /// Moves toward a target. `response` is the time, in seconds, to cover about two thirds of the way.
    /// When `adaptive` is true, large scene cuts respond up to 4x faster while small ripples stay gentle.
    func eased(toward target: LinearColour, elapsed: Double, response: Double, adaptive: Bool = false) -> LinearColour {
        let effectiveResponse: Double
        if adaptive {
            let delta = distance(to: target)
            // Smoothly ramp from 1x speed (small changes) up to 4.5x speed on abrupt scene cuts.
            let boost = 1.0 + 3.5 * min(max((delta - 0.12) / 0.45, 0), 1)
            effectiveResponse = max(0.08, response / boost)
        } else {
            effectiveResponse = response
        }
        let t = 1 - exp(-elapsed / effectiveResponse)
        return LinearColour(red: red + (target.red - red) * t,
                            green: green + (target.green - green) * t,
                            blue: blue + (target.blue - blue) * t)
    }
}

/// Reduces a picture to the one colour the strip should show.
enum PictureColour {
    private static let linear: [Double] = (0...255).map { value in
        let s = Double(value) / 255
        return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
    }

    /// Pixels darker than this count as black when looking for letterbox bars.
    private static let blackLevel: UInt8 = 10

    /// `pixels` is BGRA, `bytesPerRow` apart. At a higher `intensity` (0...1), white and grey areas count for less.
    /// `zone == .edges` emphasizes the outer perimeter that borders the wall behind a monitor.
    static func colour(of pixels: UnsafeRawBufferPointer, width: Int, height: Int, bytesPerRow: Int,
                       intensity: Double, zone: MovieSettingsPayload.SamplingZone = .fullFrame) -> LinearColour {
        guard width > 0, height > 0, pixels.count >= bytesPerRow * (height - 1) + width * 4 else { return .black }

        func isBlack(_ x: Int, _ y: Int) -> Bool {
            let i = y * bytesPerRow + x * 4
            return max(pixels[i], pixels[i + 1], pixels[i + 2]) <= blackLevel
        }

        // Skip black bars, up to a third of the picture on each side.
        var top = 0, bottom = height, left = 0, right = width
        while top < height / 3, (0..<width).allSatisfy({ isBlack($0, top) }) { top += 1 }
        while height - bottom < height / 3, (0..<width).allSatisfy({ isBlack($0, bottom - 1) }) { bottom -= 1 }
        while left < width / 3, (top..<bottom).allSatisfy({ isBlack(left, $0) }) { left += 1 }
        while width - right < width / 3, (top..<bottom).allSatisfy({ isBlack(right - 1, $0) }) { right -= 1 }

        let activeWidth = max(1, right - left)
        let activeHeight = max(1, bottom - top)
        let innerLeft = left + Int(Double(activeWidth) * 0.22)
        let innerRight = right - Int(Double(activeWidth) * 0.22)
        let innerTop = top + Int(Double(activeHeight) * 0.22)
        let innerBottom = bottom - Int(Double(activeHeight) * 0.22)

        // Vivid, bright pixels count for more. A plain average turns most scenes a muddy grey.
        let greyWeight = 0.005 + 0.145 * (1 - intensity)
        var sum = LinearColour.black, weights = 0.0, light = 0.0, areaWeight = 0.0
        for y in top..<bottom {
            let yInner = y >= innerTop && y < innerBottom
            for x in left..<right {
                let spatialWeight: Double = (zone == .edges && yInner && x >= innerLeft && x < innerRight) ? 0.12 : 1.0
                let i = y * bytesPerRow + x * 4
                let b = linear[Int(pixels[i])], g = linear[Int(pixels[i + 1])], r = linear[Int(pixels[i + 2])]
                let peak = max(r, g, b)
                light += peak * spatialWeight
                areaWeight += spatialWeight
                guard peak > 0 else { continue }
                let weight = spatialWeight * peak * (greyWeight + (peak - min(r, g, b)) / peak)
                sum.red += r * weight
                sum.green += g * weight
                sum.blue += b * weight
                weights += weight
            }
        }
        guard weights > 0, sum.peak > 0, areaWeight > 0 else { return .black }

        // Films sit low in linear light, so lift the level while keeping the hue.
        let average = light / areaWeight
        let level = min(1, 1.15 * pow(average, 0.45))
        let scale = level / sum.peak
        return LinearColour(red: sum.red * scale, green: sum.green * scale, blue: sum.blue * scale)
    }
}

import Foundation

/// Software-streamed organic lighting scenes that go far beyond the controller's built-in firmware effects.
/// Streamed smoothly at ~15 Hz while connected on iPhone or Mac, staying well below photosensitive thresholds.
enum AmbientScene: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case candlelight
    case fireplace
    case aurora
    case oceanDrift
    case sunsetGlow
    case breathing

    var id: String { rawValue }

    var name: String {
        switch self {
        case .candlelight: "Candlelight"
        case .fireplace: "Hearth"
        case .aurora: "Aurora"
        case .oceanDrift: "Ocean drift"
        case .sunsetGlow: "Golden hour"
        case .breathing: "Breathe"
        }
    }

    var subtitle: String {
        switch self {
        case .candlelight: "Soft, warm flickering flame"
        case .fireplace: "Deep glowing embers and warm crackle"
        case .aurora: "Slow drift of emerald, teal, and violet"
        case .oceanDrift: "Calm sapphire and turquoise swell"
        case .sunsetGlow: "Slow horizon melt from rose to amber"
        case .breathing: "Peaceful 4-4-6-2 mindfulness rhythm"
        }
    }

    var symbol: String {
        switch self {
        case .candlelight: "flame.fill"
        case .fireplace: "fireplace.fill"
        case .aurora: "sparkles"
        case .oceanDrift: "water.waves"
        case .sunsetGlow: "sunset.fill"
        case .breathing: "wind"
        }
    }

    /// Representative swatches used on cards, tiles, and DayBar.
    var colours: [RGB] {
        switch self {
        case .candlelight: [RGB(255, 145, 45), RGB(255, 185, 85), RGB(240, 115, 30)]
        case .fireplace: [RGB(255, 78, 18), RGB(255, 128, 32), RGB(210, 42, 8)]
        case .aurora: [RGB(40, 235, 155), RGB(35, 175, 235), RGB(145, 80, 255)]
        case .oceanDrift: [RGB(15, 115, 255), RGB(0, 195, 225), RGB(40, 75, 215)]
        case .sunsetGlow: [RGB(255, 95, 80), RGB(255, 145, 55), RGB(225, 65, 130)]
        case .breathing: [RGB(130, 175, 255), RGB(190, 165, 255), RGB(255, 200, 140)]
        }
    }

    /// Deterministic colour and relative level (0.15...1.0) at a given timestamp and speed (0...100).
    func sample(at time: TimeInterval, speed: Int = 50) -> (colour: RGB, level: Double) {
        let rate = 0.45 + 1.15 * (Double(min(max(speed, 0), 100)) / 100.0)
        let t = time * rate

        switch self {
        case .candlelight:
            // Layered slow irrational harmonics produce organic, non-repeating candle warmth.
            let wave = 0.5 + 0.25 * sin(t * 1.7) + 0.15 * sin(t * 2.93 + 1.1) + 0.1 * sin(t * 4.37 + 2.4)
            let clamped = min(max(wave, 0), 1)
            let colour = RGB(240, 105, 22).blended(with: RGB(255, 192, 88), t: clamped)
            return (colour, 0.70 + 0.30 * clamped)

        case .fireplace:
            let ember = 0.5 + 0.28 * sin(t * 1.3) + 0.14 * sin(t * 3.17 + 0.7) + 0.08 * cos(t * 5.1)
            let clamped = min(max(ember, 0), 1)
            let colour = RGB(205, 36, 8).blended(with: RGB(255, 138, 34), t: clamped)
            return (colour, 0.58 + 0.42 * clamped)

        case .aurora:
            let palette = [RGB(32, 235, 148), RGB(22, 185, 225), RGB(128, 78, 255), RGB(56, 210, 185)]
            let c = cycle(palette, phase: t * 0.11)
            let shimmer = 0.78 + 0.22 * (0.5 + 0.5 * sin(t * 0.65))
            return (c, shimmer)

        case .oceanDrift:
            let palette = [RGB(16, 92, 245), RGB(0, 178, 225), RGB(10, 215, 195), RGB(28, 68, 200)]
            let c = cycle(palette, phase: t * 0.09)
            let swell = 0.68 + 0.32 * (0.5 + 0.5 * sin(t * 0.42))
            return (c, swell)

        case .sunsetGlow:
            let palette = [RGB(255, 152, 58), RGB(255, 92, 68), RGB(215, 62, 128), RGB(255, 125, 42)]
            let c = cycle(palette, phase: t * 0.08)
            let glow = 0.76 + 0.24 * (0.5 + 0.5 * cos(t * 0.35))
            return (c, glow)

        case .breathing:
            // 16-second cycle at default speed: 4s inhale, 4s hold, 6s exhale, 2s rest.
            let cyclePos = (time * (0.6 + 0.8 * Double(speed) / 100.0)).truncatingRemainder(dividingBy: 16.0)
            let pos = cyclePos < 0 ? cyclePos + 16.0 : cyclePos
            let breath: Double
            if pos < 4.0 {
                // Smooth sine inhale 0 -> 1
                breath = 0.5 - 0.5 * cos(.pi * pos / 4.0)
            } else if pos < 8.0 {
                breath = 1.0
            } else if pos < 14.0 {
                // Gentle exhale 1 -> 0
                breath = 0.5 + 0.5 * cos(.pi * (pos - 8.0) / 6.0)
            } else {
                breath = 0.0
            }
            let c = RGB(96, 132, 235).blended(with: RGB(255, 208, 155), t: breath)
            return (c, 0.22 + 0.78 * breath)
        }
    }

    /// Applies relative level directly onto RGB channels so streaming works without spamming brightness packets.
    func streamedRGB(at time: TimeInterval, speed: Int = 50) -> RGB {
        let s = sample(at: time, speed: speed)
        func scale(_ c: UInt8) -> UInt8 { UInt8((Double(c) * s.level).rounded()) }
        return RGB(scale(s.colour.red), scale(s.colour.green), scale(s.colour.blue))
    }

    private func cycle(_ palette: [RGB], phase: Double) -> RGB {
        let wrapped = phase.truncatingRemainder(dividingBy: Double(palette.count))
        let pos = wrapped < 0 ? wrapped + Double(palette.count) : wrapped
        let i = Int(pos) % palette.count
        let next = (i + 1) % palette.count
        let frac = pos - floor(pos)
        // Smoothstep easing between palette stops.
        let smooth = frac * frac * (3 - 2 * frac)
        return palette[i].blended(with: palette[next], t: smooth)
    }
}

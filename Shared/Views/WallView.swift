import SwiftUI

/// The strip, stuck across a dusk plaster wall, casting realistic scalloped light downward.
struct WallView: View {
    var light: LightState
    var isLive: Bool
    var tapeY: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var dimming: Double { 0.24 + 0.76 * Double(light.brightness) / 100 }

    private var shouldAnimateContinuously: Bool {
        isLive && light.isOn && (light.mode == .effect || light.mode == .scene) && !reduceMotion
    }

    var body: some View {
        if shouldAnimateContinuously {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                if light.mode == .scene {
                    let s = light.scene.sample(at: t, speed: light.effectSpeed)
                    LitWall(
                        red: Double(s.colour.red) / 255,
                        green: Double(s.colour.green) / 255,
                        blue: Double(s.colour.blue) / 255,
                        level: s.level * dimming,
                        tapeY: tapeY
                    )
                } else {
                    let now = light.effect.preview(at: t, speed: light.effectSpeed)
                    LitWall(red: now.red, green: now.green, blue: now.blue, level: now.level * dimming, tapeY: tapeY)
                }
            }
        } else {
            let colour: RGB = switch light.mode {
            case .colour: light.colour
            case .effect: light.effect.colours[0]
            case .scene: light.scene.colours[0]
            }
            let level = isLive && light.isOn ? dimming : 0
            LitWall(red: Double(colour.red) / 255, green: Double(colour.green) / 255, blue: Double(colour.blue) / 255,
                    level: level, tapeY: tapeY)
                .animation(.easeOut(duration: 0.35), value: level)
                .animation(.easeOut(duration: 0.22), value: colour)
        }
    }
}

private struct LitWall: View, Animatable {
    var red: Double
    var green: Double
    var blue: Double
    var level: Double
    var tapeY: CGFloat

    nonisolated var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get { .init(.init(red, green), .init(blue, level)) }
        set { red = newValue.first.first; green = newValue.first.second; blue = newValue.second.first; level = newValue.second.second }
    }

    var body: some View {
        Canvas { context, size in
            let colour = Color(.sRGB, red: red, green: green, blue: blue)
            let pitch = size.width / 7
            let leds = (0..<7).map { CGPoint(x: (CGFloat($0) + 0.5) * pitch, y: tapeY) }

            // Always-dark graphite showcase well (#1C1C1F -> #151517) so emitted LED light retains deep contrast in both themes.
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(stops: [
                    .init(color: DS.Colors.showcaseTop.mix(with: .black, by: 0.10), location: 0),
                    .init(color: DS.Colors.showcaseTop, location: 0.28),
                    .init(color: DS.Colors.showcaseBottom, location: 1),
                ]),
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: size.height)
            ))

            if level > 0 {
                var glow = context
                glow.blendMode = .screen

                // Broad even wall wash beneath the strip.
                glow.fill(Path(CGRect(x: 0, y: tapeY, width: size.width, height: size.height - tapeY)), with: .linearGradient(
                    Gradient(stops: [
                        .init(color: colour.opacity(0.68 * level), location: 0),
                        .init(color: colour.opacity(0.36 * level), location: 0.42),
                        .init(color: colour.opacity(0.12 * level), location: 0.85),
                        .init(color: colour.opacity(0.04 * level), location: 1),
                    ]),
                    startPoint: CGPoint(x: 0, y: tapeY),
                    endPoint: CGPoint(x: 0, y: size.height)
                ))

                // Soft upward ceiling bounce kept restrained so status bar text stays legible.
                glow.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: tapeY)), with: .linearGradient(
                    Gradient(colors: [colour.opacity(0.06 * level), colour.opacity(0.48 * level)]),
                    startPoint: CGPoint(x: 0, y: max(0, tapeY - 56)),
                    endPoint: CGPoint(x: 0, y: tapeY)
                ))

                // Distinct volumetric optical scallops beneath each 5050 emitter.
                glow.clip(to: Path(CGRect(x: 0, y: tapeY, width: size.width, height: size.height - tapeY)))
                for led in leds {
                    let outerRadius = pitch * 1.48
                    glow.fill(
                        Path(ellipseIn: CGRect(x: led.x - outerRadius, y: led.y - outerRadius * 0.7,
                                               width: outerRadius * 2, height: outerRadius * 2.15)),
                        with: .radialGradient(
                            Gradient(stops: [
                                .init(color: colour.mix(with: .white, by: 0.2).opacity(0.65 * level), location: 0),
                                .init(color: colour.opacity(0.32 * level), location: 0.4),
                                .init(color: colour.opacity(0), location: 1),
                            ]),
                            center: CGPoint(x: led.x, y: led.y + 8),
                            startRadius: 0,
                            endRadius: outerRadius
                        )
                    )
                }
            }

            drawTape(in: context, width: size.width, pitch: pitch, leds: leds, colour: colour)

            // Crisp architectural skirting board lip shadow along the bottom edge.
            context.fill(Path(CGRect(x: 0, y: size.height - 1.5, width: size.width, height: 1.5)),
                         with: .color(.white.opacity(0.08 + 0.08 * level)))
        }
        .background(Color.wall)
        .accessibilityHidden(true)
    }

    private func drawTape(in context: GraphicsContext, width: CGFloat, pitch: CGFloat, leds: [CGPoint], colour: Color) {
        let height: CGFloat = 30
        let tape = CGRect(x: 0, y: tapeY - height / 2, width: width, height: height)

        // Realistic cast shadow behind the flexible PCB strip.
        var shadowed = context
        shadowed.addFilter(.shadow(color: .black.opacity(0.42), radius: 4, y: 2.5))
        shadowed.fill(Path(tape), with: .linearGradient(
            Gradient(colors: [
                Color.tape.mix(with: .white, by: 0.06).mix(with: .black, by: 0.28 * (1 - level)),
                Color.tape.mix(with: .black, by: 0.34 * (1 - level)),
            ]),
            startPoint: CGPoint(x: 0, y: tape.minY),
            endPoint: CGPoint(x: 0, y: tape.maxY)
        ))

        // Subtle PCB trace lines running along the strip.
        for offset in [CGFloat(5.5), CGFloat(24.5)] {
            var trace = Path()
            trace.move(to: CGPoint(x: 0, y: tape.minY + offset))
            trace.addLine(to: CGPoint(x: width, y: tape.minY + offset))
            context.stroke(trace, with: .color(.black.opacity(0.06)), lineWidth: 1)
        }

        // Copper solder pads with subtle metallic sheen and cut lines every third LED.
        for x in [pitch * 2, pitch * 5] {
            for row in 0..<4 {
                let pad = CGRect(x: x - 6.5, y: tape.minY + 3.5 + CGFloat(row) * 6, width: 13, height: 4.2)
                context.fill(Path(roundedRect: pad, cornerRadius: 1.6), with: .linearGradient(
                    Gradient(colors: [Color.copper.mix(with: .white, by: 0.22), Color.copper.mix(with: .black, by: 0.14)]),
                    startPoint: CGPoint(x: pad.minX, y: pad.minY),
                    endPoint: CGPoint(x: pad.minX, y: pad.maxY)
                ))
            }
            var cut = Path()
            cut.move(to: CGPoint(x: x, y: tape.minY))
            cut.addLine(to: CGPoint(x: x, y: tape.maxY))
            context.stroke(cut, with: .color(.black.opacity(0.55)), lineWidth: 0.75)
        }

        // 5050 SMD LED packages: white ceramic housing, recessed reflector cup, glowing emitter die & specular glint.
        for led in leds {
            let housing = CGRect(x: led.x - 11, y: led.y - 11, width: 22, height: 22)
            context.fill(Path(roundedRect: housing, cornerRadius: 3.5),
                         with: .color(.white.mix(with: .black, by: 0.24 * (1 - level))))
            context.stroke(Path(roundedRect: housing, cornerRadius: 3.5),
                           with: .color(.black.opacity(0.16)), lineWidth: 0.6)

            let lensRect = housing.insetBy(dx: 2.5, dy: 2.5)
            let lens = Path(ellipseIn: lensRect)
            context.fill(lens, with: .color(Color(white: 0.56)))

            if level > 0 {
                // Bright radial emitter hotspot inside the silicone lens.
                context.fill(lens, with: .radialGradient(
                    Gradient(stops: [
                        .init(color: colour.mix(with: .white, by: 0.55).opacity(0.45 + 0.55 * level), location: 0),
                        .init(color: colour.mix(with: .white, by: 0.15).opacity(0.35 + 0.65 * level), location: 0.65),
                        .init(color: colour.opacity(0.35 + 0.65 * level), location: 1),
                    ]),
                    center: CGPoint(x: led.x, y: led.y),
                    startRadius: 0,
                    endRadius: lensRect.width * 0.55
                ))
            }

            // Tiny glass specular glint on top-left of lens.
            let glint = CGRect(x: led.x - 4.5, y: led.y - 5, width: 3.6, height: 2.4)
            context.fill(Path(ellipseIn: glint), with: .color(.white.opacity(level > 0 ? 0.55 : 0.22)))
            context.stroke(lens, with: .color(.black.opacity(0.22)), lineWidth: 0.75)
        }
    }
}

extension StripEffect {
    /// An on-screen impression of the effect. Its timing is illustrative: the controller runs its own clock.
    func preview(at time: TimeInterval, speed: Int) -> (red: Double, green: Double, blue: Double, level: Double) {
        // At most 1.5 steps a second, well under the rate that can trigger photosensitive seizures.
        let position = time * (0.25 + 1.25 * Double(speed) / 100)
        let step = Int(position)
        let phase = position - Double(step)
        let from = colours[step % colours.count]
        let to = colours[(step + 1) % colours.count]

        func mix(_ a: UInt8, _ b: UInt8, _ t: Double) -> Double { (Double(a) * (1 - t) + Double(b) * t) / 255 }
        let t = style == .fade ? phase : 0
        let level: Double = switch style {
        case .jump: 1
        case .blink: phase < 0.5 ? 1 : 0.02
        case .fade: colours.count == 1 ? 0.5 + 0.5 * cos(position * .pi) : 1
        }
        return (mix(from.red, to.red, t), mix(from.green, to.green, t), mix(from.blue, to.blue, t), level)
    }
}

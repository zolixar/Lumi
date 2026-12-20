import SwiftUI

extension Color {
    /// Panels on the skirting board.
    static let panel = Color(red: 0x2C / 255, green: 0x30 / 255, blue: 0x45 / 255)
    /// Elevated subtle rim highlight on panels.
    static let panelStroke = Color.white.opacity(0.09)
    /// Copper solder pads, lightened enough to read as an accent on the dark panels.
    static let accent = Color(red: 0xE3 / 255, green: 0xA6 / 255, blue: 0x6B / 255)
}

/// A small patch of wall lit by a look: what a mode will do to the room.
struct LookSample: View {
    var colours: [RGB]
    var brightness: Double
    var ledCount = 3
    /// Thinner tape, for small widget tiles.
    var isCompact = false

    /// The wall with the strip off.
    static func off(ledCount: Int) -> LookSample {
        var sample = LookSample(colours: [RGB(158, 158, 158)], ledCount: ledCount)
        sample.brightness = 0
        return sample
    }

    init(_ look: Look, ledCount: Int = 3) {
        colours = look.colours
        brightness = 0.32 + 0.68 * Double(look.brightness) / 100
        self.ledCount = ledCount
    }

    init(colours: [RGB], ledCount: Int) {
        self.colours = colours
        brightness = 1
        self.ledCount = ledCount
    }

    var body: some View {
        Canvas { context, size in
            let pitch = size.width / CGFloat(ledCount), scale: CGFloat = isCompact ? 0.72 : 1, y = 16 * scale
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color.wall, Color.wall.mix(with: .skirting, by: 0.45)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
            ))

            if brightness > 0 {
                var glow = context
                glow.blendMode = .screen
                for led in 0..<ledCount {
                    let colour = colours[led % colours.count].color
                    let centre = CGPoint(x: (CGFloat(led) + 0.5) * pitch, y: y + 4 * scale)
                    let radius = max(size.height * 1.15, pitch * 1.25)
                    glow.fill(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
                              with: .radialGradient(Gradient(stops: [
                                  .init(color: colour.mix(with: .white, by: 0.12).opacity(0.75 * brightness), location: 0),
                                  .init(color: colour.opacity(0.32 * brightness), location: 0.44),
                                  .init(color: colour.opacity(0), location: 1),
                              ]), center: centre, startRadius: 0, endRadius: radius))
                }
            }

            // Subtle dark bottom scrim so mode labels always pop crisply.
            context.fill(Path(CGRect(x: 0, y: size.height * 0.45, width: size.width, height: size.height * 0.55)),
                         with: .linearGradient(Gradient(colors: [.clear, .black.opacity(0.36)]),
                                               startPoint: CGPoint(x: 0, y: size.height * 0.45),
                                               endPoint: CGPoint(x: 0, y: size.height)))

            var shadowed = context
            shadowed.addFilter(.shadow(color: .black.opacity(0.32), radius: 2, y: 1.5))
            shadowed.fill(Path(CGRect(x: 0, y: y - 7 * scale, width: size.width, height: 14 * scale)),
                          with: .color(.tape.mix(with: .black, by: brightness == 0 ? 0.3 : 0)))

            for led in 0..<ledCount {
                let c = colours[led % colours.count].color
                let box = CGRect(x: (CGFloat(led) + 0.5) * pitch - 5.5 * scale, y: y - 5.5 * scale, width: 11 * scale, height: 11 * scale)
                context.fill(Path(roundedRect: box, cornerRadius: 2.2), with: .color(.white.mix(with: .black, by: brightness == 0 ? 0.22 : 0)))
                let lens = Path(ellipseIn: box.insetBy(dx: 1.1, dy: 1.1))
                context.fill(lens, with: .color(brightness > 0 ? c.mix(with: .white, by: 0.15) : Color(white: 0.58)))
                context.stroke(lens, with: .color(.black.opacity(0.18)), lineWidth: 0.6)
            }
        }
        .accessibilityHidden(true)
    }
}

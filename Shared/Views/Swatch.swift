import SwiftUI

struct Swatch: Identifiable, Hashable, Sendable {
    let name: String
    let rgb: RGB
    var id: String { name }

    private static let hueTable: [(String, Double)] = [
        ("red", 0), ("orange", 22), ("yellow", 48), ("green", 120),
        ("turquoise", 170), ("blue", 240), ("purple", 275), ("pink", 325),
    ]

    private static func row(_ prefix: String, saturation: Double) -> [Swatch] {
        hueTable.map { name, hue in
            Swatch(name: (prefix + name).capitalizedFirst, rgb: RGB(hue: hue, saturation: saturation))
        }
    }

    static let hues = row("", saturation: 1)
    static let warmWhite = Swatch(name: "Warm white", rgb: RGB(255, 190, 110))
    static let softWhite = Swatch(name: "Soft white", rgb: RGB(255, 222, 170))
    static let white = Swatch(name: "White", rgb: RGB(255, 255, 255))
    static let whites: [Swatch] = [
        Swatch(name: "Candlelight", rgb: RGB(255, 130, 40)),
        Swatch(name: "Amber white", rgb: RGB(255, 160, 75)),
        warmWhite,
        softWhite,
        white,
        Swatch(name: "Daylight", rgb: RGB(225, 235, 255)),
        Swatch(name: "Cool white", rgb: RGB(195, 215, 255)),
        Swatch(name: "Ice", rgb: RGB(160, 195, 255)),
    ]

    /// Rows of the colour grid, strongest first.
    static let grid: [[Swatch]] = [
        hues, row("soft ", saturation: 0.7), row("pale ", saturation: 0.4), whites,
    ]

    static func name(for rgb: RGB) -> String {
        grid.joined().first { $0.rgb == rgb }?.name ?? "Custom colour"
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

extension RGB {
    var color: Color { Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255) }

    init(_ color: Color, in environment: EnvironmentValues) {
        let resolved = color.resolve(in: environment)
        func byte(_ value: Float) -> UInt8 { UInt8((min(max(value, 0), 1) * 255).rounded()) }
        self.init(byte(resolved.red), byte(resolved.green), byte(resolved.blue))
    }
}

/// The room Lumi draws: a plaster wall at dusk above a darker skirting board.
extension Color {
    static let wall = Color(red: 0x3A / 255, green: 0x3F / 255, blue: 0x55 / 255)
    static let skirting = Color(red: 0x20 / 255, green: 0x23 / 255, blue: 0x33 / 255)
    static let tape = Color(red: 0xE4 / 255, green: 0xE3 / 255, blue: 0xDC / 255)
    static let copper = Color(red: 0xC0 / 255, green: 0x84 / 255, blue: 0x4A / 255)
}

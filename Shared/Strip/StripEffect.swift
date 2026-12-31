import Foundation

/// The controller's built-in animations. Codes are from arduino12/ble_rgb_led_strip_controller.
struct StripEffect: Identifiable, Hashable, Sendable {
    enum Style: String, CaseIterable, Sendable {
        case fade = "Fade", jump = "Jump", blink = "Blink"
    }

    let code: UInt8
    let style: Style
    let colours: [RGB]
    let name: String

    var id: UInt8 { code }

    /// Short enough for a chip: "7-colour fade", "Red/Blue jump", "Green pulse".
    var shortName: String {
        let what = colours.count > 2 ? "\(colours.count)-colour" : colours.compactMap { colour in
            Self.seven.firstIndex(of: colour).map { Self.names[$0].capitalized }
        }.joined(separator: "/")
        // One colour has nothing to fade into, so it swells and sinks.
        let how = style == .fade && colours.count == 1 ? "pulse" : style.rawValue.lowercased()
        return "\(what) \(how)"
    }

    static func with(code: UInt8) -> StripEffect { all.first { $0.code == code } ?? all[0] }

    private static let r = RGB(255, 0, 0), g = RGB(0, 255, 0), b = RGB(0, 0, 255)
    private static let y = RGB(255, 255, 0), c = RGB(0, 255, 255), m = RGB(255, 0, 255), w = RGB(255, 255, 255)
    private static let seven = [r, g, b, y, c, m, w]
    private static let names = ["red", "green", "blue", "yellow", "cyan", "magenta", "white"]

    static let all: [StripEffect] = {
        var list: [StripEffect] = [
            .init(code: 0x8a, style: .fade, colours: seven, name: "Fade seven colours"),
            .init(code: 0x89, style: .fade, colours: [r, g, b], name: "Fade red, green, blue"),
            .init(code: 0x92, style: .fade, colours: [r, g], name: "Fade red and green"),
            .init(code: 0x93, style: .fade, colours: [r, b], name: "Fade red and blue"),
            .init(code: 0x94, style: .fade, colours: [g, b], name: "Fade green and blue"),
        ]
        for (i, colour) in seven.enumerated() {
            list.append(.init(code: 0x8b + UInt8(i), style: .fade, colours: [colour], name: "Fade \(names[i])"))
        }
        list.append(.init(code: 0x88, style: .jump, colours: seven, name: "Jump seven colours"))
        list.append(.init(code: 0x87, style: .jump, colours: [r, g, b], name: "Jump red, green, blue"))
        list.append(.init(code: 0x95, style: .blink, colours: seven, name: "Blink seven colours"))
        for (i, colour) in seven.enumerated() {
            list.append(.init(code: 0x96 + UInt8(i), style: .blink, colours: [colour], name: "Blink \(names[i])"))
        }
        return list
    }()
}

import Foundation

/// A named look, shown to people as a mode. Shared across iPhone, Mac, and Widgets.
struct Preset: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var symbol: String
    var look: Look

    static let symbols = [
        "lightbulb.fill", "book.fill", "desktopcomputer", "leaf.fill",
        "cup.and.saucer.fill", "moon.stars.fill", "sunset.fill", "water.waves",
        "flame.fill", "heart.fill", "gamecontroller.fill", "party.popper.fill",
        "music.note", "bed.double.fill", "sparkles", "snowflake",
        "film.fill", "sun.max.fill", "wind", "fireplace.fill",
        "headphones", "bolt.fill", "moon.fill", "star.fill",
    ]

    private static func builtIn(_ number: Int, _ name: String, _ symbol: String, _ look: Look) -> Preset {
        Preset(id: UUID(uuidString: String(format: "4C554D49-0000-4000-8000-%012d", number))!, name: name, symbol: symbol, look: look)
    }

    static let builtIns = [
        builtIn(1, "Focus", "desktopcomputer", .colour(RGB(225, 235, 255))),
        builtIn(2, "Reading", "book.fill", .colour(RGB(255, 222, 170), brightness: 85)),
        builtIn(3, "Relax", "cup.and.saucer.fill", .colour(RGB(255, 140, 50), brightness: 50)),
        builtIn(4, "Sunset", "sunset.fill", .colour(RGB(255, 70, 30), brightness: 70)),
        builtIn(5, "Ocean", "water.waves", .effect(0x94, speed: 20)),
        builtIn(6, "Gaming", "gamecontroller.fill", .colour(RGB(150, 0, 255))),
        builtIn(7, "Party", "party.popper.fill", .effect(0x88, speed: 70)),
        builtIn(8, "Night", "moon.stars.fill", .colour(RGB(255, 40, 0), brightness: 10)),
    ]
}

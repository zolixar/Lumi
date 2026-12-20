#if canImport(ActivityKit) && os(iOS)
import ActivityKit
import Foundation

/// Live Activity shown on the Lock Screen and Dynamic Island for Movie Mode, Sleep Timers, and Living Light scenes.
struct LumiActivityAttributes: ActivityAttributes {
    enum Kind: String, Codable, Hashable, Sendable {
        case movie
        case sleepTimer
        case scene
    }

    struct ContentState: Codable, Hashable, Sendable {
        var kind: Kind
        var title: String
        var subtitle: String
        var primaryColour: RGB
        var secondaryColour: RGB
        var timerEnd: Date?
        var isScreenDark: Bool = false
    }

    var startedAt: Date
}
#endif

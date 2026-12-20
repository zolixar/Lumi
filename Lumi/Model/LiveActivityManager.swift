import ActivityKit
import Foundation

/// Manages Lumi's Lock Screen & Dynamic Island Live Activity for Movie Mode, Sleep Timers, and Living Light scenes.
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private var activity: Activity<LumiActivityAttributes>?

    private init() {
        activity = Activity<LumiActivityAttributes>.activities.first
    }

    func sync() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let strip = StripController.shared
        let mac = MacLink.shared

        let desired: LumiActivityAttributes.ContentState?
        if mac.isMovieOn {
            let colour = mac.liveColour ?? RGB(70, 145, 255)
            desired = .init(
                kind: .movie,
                title: mac.isAudioReactive ? "Movie + Music" : "Movie mode",
                subtitle: mac.isScreenDark ? "Screen looks dark (DRM?)" : "Following your Mac",
                primaryColour: colour,
                secondaryColour: RGB(230, 80, 140),
                timerEnd: nil,
                isScreenDark: mac.isScreenDark
            )
        } else if let end = Lights.activeSleepTimerEndsAt, end > .now {
            desired = .init(
                kind: .sleepTimer,
                title: "Sleep timer",
                subtitle: "Fading lights off",
                primaryColour: strip.light.colour,
                secondaryColour: RGB(255, 130, 40),
                timerEnd: end,
                isScreenDark: false
            )
        } else if strip.link == .connected, strip.light.isOn, strip.light.mode == .scene {
            let scene = strip.light.scene
            desired = .init(
                kind: .scene,
                title: scene.name,
                subtitle: "\(strip.light.brightness)% · Living light",
                primaryColour: scene.colours.first ?? RGB(255, 150, 50),
                secondaryColour: scene.colours.last ?? RGB(255, 90, 30),
                timerEnd: nil,
                isScreenDark: false
            )
        } else {
            desired = nil
        }

        if let desired {
            let content = ActivityContent(state: desired, staleDate: desired.timerEnd ?? Date.now.addingTimeInterval(3600))
            if let existing = activity, existing.activityState == .active {
                Task { await existing.update(content) }
            } else {
                let attributes = LumiActivityAttributes(startedAt: .now)
                activity = try? Activity.request(attributes: attributes, content: content, pushType: nil)
            }
        } else if let existing = activity {
            activity = nil
            Task { await existing.end(nil, dismissalPolicy: .immediate) }
        }
    }
}

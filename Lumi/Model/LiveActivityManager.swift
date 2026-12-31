import ActivityKit
import Foundation

/// Manages Lumi's Lock Screen & Dynamic Island Live Activity for Movie Mode, Sleep Timers, and Living Light scenes.
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private var wanted: LumiActivityAttributes.ContentState?
    private var isStale = false
    private var worker: Task<Void, Never>?

    private init() {}

    /// Notes what should be shown and lets one worker bring it about. Requests and endings take a while, and two at once
    /// could leave two activities behind.
    func sync() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        wanted = desired()
        isStale = true
        guard worker == nil else { return }
        worker = Task {
            while isStale {
                isStale = false
                await show(wanted)
            }
            worker = nil
        }
    }

    private func show(_ state: LumiActivityAttributes.ContentState?) async {
        let running = Activity<LumiActivityAttributes>.activities
        let current = state == nil ? nil : running.first { $0.activityState == .active || $0.activityState == .stale }
        for activity in running where activity.id != current?.id {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        // It may have changed again while the old ones ended.
        guard let state, !isStale else { return }
        let content = ActivityContent(state: state, staleDate: state.timerEnd ?? Date.now.addingTimeInterval(3600))
        if let current {
            if current.content.state != state { await current.update(content) }
        } else {
            // Fails while the app is in the background. The next change tries again.
            _ = try? Activity.request(attributes: LumiActivityAttributes(startedAt: .now), content: content, pushType: nil)
        }
    }

    private func desired() -> LumiActivityAttributes.ContentState? {
        let strip = StripController.shared
        let mac = MacLink.shared

        if mac.isMovieOn {
            let colour = mac.liveColour ?? RGB(70, 145, 255)
            return .init(
                kind: .movie,
                title: mac.isAudioReactive ? "Movie + Music" : "Movie mode",
                subtitle: mac.isScreenDark ? "Screen looks dark (DRM?)" : "Following your Mac",
                primaryColour: colour,
                secondaryColour: RGB(230, 80, 140),
                timerEnd: nil,
                isScreenDark: mac.isScreenDark
            )
        } else if let end = Lights.activeSleepTimerEndsAt, end > .now {
            return .init(
                kind: .sleepTimer,
                title: "Sleep timer",
                subtitle: "Fading lights off",
                primaryColour: strip.light.colour,
                secondaryColour: RGB(255, 130, 40),
                timerEnd: end,
                isScreenDark: false
            )
        } else if strip.link == .connected || Lights.isRelayingViaMac, strip.light.isOn, strip.light.mode == .scene {
            let scene = strip.light.scene
            return .init(
                kind: .scene,
                title: scene.name,
                subtitle: "\(strip.light.brightness)% · Living light",
                primaryColour: scene.colours.first ?? RGB(255, 150, 50),
                secondaryColour: scene.colours.last ?? RGB(255, 90, 30),
                timerEnd: nil,
                isScreenDark: false
            )
        }
        return nil
    }
}

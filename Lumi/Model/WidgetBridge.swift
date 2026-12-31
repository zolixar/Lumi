import Foundation
import Observation
import WidgetKit

/// Keeps the widgets, Control Centre buttons, and Dynamic Island Live Activity showing what Lumi last did.
@MainActor
enum WidgetBridge {
    private static var pending: Task<Void, Never>?

    /// Follows changes made in the app. Dragging a slider makes many, so they're gathered up first.
    static func start() {
        withObservationTracking {
            _ = StripController.shared.light
            _ = StripController.shared.sleepTimerEndsAt
            _ = MacLink.shared.isMovieOn
            _ = MacLink.shared.liveColour
            _ = MacLink.shared.isScreenDark
            _ = MacLink.shared.remoteSleepTimerEndsAt
            _ = PresetStore.shared.presets
            _ = AutomationStore.shared.automations
        } onChange: {
            Task { @MainActor in
                start()
                pending?.cancel()
                pending = Task {
                    try? await Task.sleep(for: .seconds(0.6))
                    if !Task.isCancelled { publish() }
                }
            }
        }
    }

    /// The widgets show the accent too, and it isn't part of the snapshot.
    static func redraw() { WidgetCenter.shared.reloadAllTimelines() }

    /// Call directly at the end of a background action, because iOS may suspend the app right after.
    static func publish(problem: String? = nil) {
        pending?.cancel()
        var snapshot = Snapshot(
            light: StripController.shared.light,
            isMovieOn: MacLink.shared.isMovieOn,
            presets: PresetStore.shared.presets,
            automations: AutomationStore.shared.automations,
            sleepTimerEndsAt: Lights.activeSleepTimerEndsAt,
            macLiveColour: MacLink.shared.liveColour
        )
        if let problem { snapshot.problem = .init(text: problem, date: .now) }
        LiveActivityManager.shared.sync()
        guard snapshot != Snapshot.load() else { return }
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
    }
}

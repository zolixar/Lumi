import Observation
import UIKit

/// Where the app is: the chosen tab, what is open over it, and the message at the bottom.
@MainActor @Observable
final class Router {
    enum Screen: String, CaseIterable, Identifiable {
        case home, modes, effects, automations
        var id: String { rawValue }

        /// The word in the dock. "Automations" is too long for it, and stays the title of that screen.
        var title: String { self == .automations ? "Schedule" : rawValue.capitalized }

        var symbol: String {
            switch self {
            case .home: "house"
            case .modes: "square.grid.2x2"
            case .effects: "sparkles"
            case .automations: "clock"
            }
        }
    }

    /// What just happened, with a way back. It leaves by itself.
    struct Toast: Identifiable {
        let id = UUID()
        let message: String
        let undo: () -> Void
    }

    var screen = Screen.home
    var showsSettings = false
    var newMode: Preset?
    var newAutomation: Automation?
    /// How much room the sliders of Effects take above the dock, so a message can appear above them.
    var effectsBarHeight: CGFloat = 0
    private(set) var toast: Toast?
    @ObservationIgnored private var toastTimer: Task<Void, Never>?

    func open(_ url: URL) {
        guard let host = url.host() else { return }
        if host == "settings" {
            showsSettings = true
        } else if let screen = Screen(rawValue: host) {
            showsSettings = false
            self.screen = screen
        }
    }

    func createMode() {
        newMode = Preset(name: "", symbol: Preset.symbols[0], look: StripController.shared.light.look)
    }

    var canCreateAutomation: Bool { AutomationStore.shared.automations.count < AutomationStore.limit }

    func createAutomation() {
        guard canCreateAutomation else { return }
        newAutomation = Automation()
    }

    /// Skips the next time of one automation. It can be taken back for a few seconds.
    func skipNext(_ id: Automation.ID) {
        let store = AutomationStore.shared
        guard let automation = store.automations.first(where: { $0.id == id }) else { return }
        store.skipNext(for: id)
        WidgetBridge.publish()
        show(Toast(message: "Skipped \(automation.title) once") {
            store.clearSkip(for: id)
            WidgetBridge.publish()
        })
    }

    private func show(_ new: Toast) {
        toast = new
        UIAccessibility.post(notification: .announcement, argument: new.message)
        toastTimer?.cancel()
        toastTimer = Task {
            // VoiceOver needs longer to reach the button.
            try? await Task.sleep(for: .seconds(UIAccessibility.isVoiceOverRunning ? 15 : 5))
            if !Task.isCancelled { toast = nil }
        }
    }

    func dismissToast() {
        toastTimer?.cancel()
        toast = nil
    }
}

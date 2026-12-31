import Foundation
import Observation

@MainActor @Observable
final class AutomationStore {
    static let shared = AutomationStore()
    static let limit = 20

    private(set) var automations: [Automation] {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(automations), forKey: "automations")
            runner.automations = automations
            if MacLink.shared.isPaired { Task { await MacLink.shared.syncQuietly() } }
        }
    }

    /// Handles times that come while Lumi is open on the iPhone, when the Mac can't reach the strip.
    @ObservationIgnored private let runner = AutomationRunner(keepTrying: 60) { event in
        guard !MacLink.shared.isMovieOn else { return true } // the Mac deals with it after the film
        let strip = StripController.shared
        guard strip.link == .connected else { return false }
        event.apply(to: strip)
        return true
    }

    private init() {
        automations = UserDefaults.standard.data(forKey: "automations")
            .flatMap { try? JSONDecoder().decode([Automation].self, from: $0) } ?? []
        runner.automations = automations
    }

    func startRunning() { runner.start() }
    func stopRunning() { runner.stop() }

    func save(_ automation: Automation) {
        if let index = automations.firstIndex(where: { $0.id == automation.id }) {
            automations[index] = automation
        } else {
            automations.append(automation)
        }
        automations.sort { $0.resolvedStart() < $1.resolvedStart() }
    }

    func delete(_ automation: Automation) { automations.removeAll { $0.id == automation.id } }

    func replaceAll(_ list: [Automation]) {
        automations = Array(list.prefix(Self.limit)).sorted { $0.resolvedStart() < $1.resolvedStart() }
    }

    /// A copy right after the original, switched off so the two don't both run.
    func duplicate(_ automation: Automation) {
        guard automations.count < Self.limit else { return }
        var copy = automation
        copy.id = UUID()
        copy.name = "\(automation.title) copy"
        copy.isEnabled = false
        copy.skipUntil = nil
        save(copy)
    }

    /// Skips the very next upcoming event across all automations (or for a specific automation).
    func skipNext(for id: UUID? = nil, after now: Date = .now) {
        let targetEvent: Automation.Event?
        if let id, let target = automations.first(where: { $0.id == id }) {
            targetEvent = [target].nextEvent(after: now)
        } else {
            targetEvent = automations.nextEvent(after: now)
        }
        guard let event = targetEvent,
              let index = automations.firstIndex(where: { $0.id == event.automation }) else { return }
        var updated = automations[index]
        updated.skipUntil = event.date
        automations[index] = updated
    }

    func clearSkip(for id: UUID) {
        guard let index = automations.firstIndex(where: { $0.id == id }) else { return }
        var updated = automations[index]
        updated.skipUntil = nil
        automations[index] = updated
    }
}

extension Automation.Event {
    @MainActor func apply(to strip: StripController) {
        if fadeDuration > 2 {
            strip.apply(look, fadeDuration: fadeDuration)
        } else if let look {
            strip.apply(look)
        } else {
            strip.setPower(false)
        }
    }
}

extension Automation {
    var title: String { name.isEmpty ? "Automation" : name }

    static func time(_ minutes: Int) -> String {
        date(minutes).formatted(date: .omitted, time: .shortened)
    }

    static func date(_ minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
    }

    static func minutes(_ date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    var startHeadline: String {
        Self.anchorHeadline(anchor: startAnchor, offset: startOffset, resolved: resolvedStart())
    }

    var startSublabel: String? {
        guard startAnchor != .fixed else { return nil }
        return Self.time(resolvedStart())
    }

    static func anchorHeadline(anchor: TimeAnchor, offset: Int, resolved: Int) -> String {
        switch anchor {
        case .fixed:
            return time(resolved)
        case .sunrise, .sunset:
            let base = anchor == .sunrise ? "Sunrise" : "Sunset"
            if offset == 0 { return base }
            return offset < 0 ? "\(base) − \(abs(offset))m" : "\(base) + \(offset)m"
        }
    }

    var daysText: String {
        switch days {
        case Set(1...7): return "Every day"
        case [2, 3, 4, 5, 6]: return "Weekdays"
        case [1, 7]: return "Weekends"
        default: return Self.weekdays.filter(days.contains).map { Calendar.current.shortWeekdaySymbols[$0 - 1] }.joined(separator: ", ")
        }
    }

    /// 1...7 starting on the first day of the week here.
    static var weekdays: [Int] { (0..<7).map { (Calendar.current.firstWeekday - 1 + $0) % 7 + 1 } }

    func endingText(presets: [Preset]) -> String {
        let endLabel = Self.anchorHeadline(anchor: endAnchor, offset: endOffset, resolved: resolvedEnd())
        let suffix = endsNextDay ? " the next day" : ""
        switch ending {
        case .off: return "Turns off at \(endLabel)\(suffix)"
        case .change: return "Changes to \(endLook.name(in: presets)) at \(endLabel)\(suffix)"
        case .nothing: return "Stays on"
        }
    }

    var fadeText: String? {
        guard fadeMinutes > 0 else { return nil }
        return "\(fadeMinutes)m gradual fade"
    }

    var isCurrentlySkipped: Bool {
        if let skipUntil, skipUntil > .now { return true }
        return false
    }
}

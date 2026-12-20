import Foundation

/// Turns the lights on with one look at a set time (or sunrise/sunset), and off or to another look at a later one.
struct Automation: Codable, Hashable, Identifiable, Sendable {
    enum Ending: String, Codable, CaseIterable, Sendable { case off, change, nothing }
    enum TimeAnchor: String, Codable, CaseIterable, Sendable { case fixed, sunrise, sunset }

    var id = UUID()
    var name = ""
    var isEnabled = true
    /// Days it starts on, as Calendar weekdays: 1 is Sunday.
    var days: Set<Int> = Set(1...7)
    /// Minutes after midnight when `startAnchor == .fixed` (also fallback if no solar location is set).
    var start = 18 * 60
    var startAnchor = TimeAnchor.fixed
    /// Minutes relative to sunrise/sunset when `startAnchor != .fixed` (e.g. -30 = 30 min before sunset).
    var startOffset = 0
    var startLook = Look.colour(RGB(255, 160, 75), brightness: 80)
    var ending = Ending.off
    /// Minutes after midnight. At or before `start` means the next day.
    var end = 23 * 60
    var endAnchor = TimeAnchor.fixed
    var endOffset = 0
    var endLook = Look.colour(RGB(255, 130, 40), brightness: 20)
    /// Optional gradual fade duration in minutes (0 = instant).
    var fadeMinutes = 0
    /// Events at or before this timestamp are skipped once (e.g. "Skip tonight").
    var skipUntil: Date? = nil

    init(id: UUID = UUID(), name: String = "", isEnabled: Bool = true, days: Set<Int> = Set(1...7),
         start: Int = 18 * 60, startAnchor: TimeAnchor = .fixed, startOffset: Int = 0,
         startLook: Look = .colour(RGB(255, 160, 75), brightness: 80),
         ending: Ending = .off, end: Int = 23 * 60, endAnchor: TimeAnchor = .fixed, endOffset: Int = 0,
         endLook: Look = .colour(RGB(255, 130, 40), brightness: 20),
         fadeMinutes: Int = 0, skipUntil: Date? = nil) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.days = days
        self.start = start
        self.startAnchor = startAnchor
        self.startOffset = startOffset
        self.startLook = startLook
        self.ending = ending
        self.end = end
        self.endAnchor = endAnchor
        self.endOffset = endOffset
        self.endLook = endLook
        self.fadeMinutes = fadeMinutes
        self.skipUntil = skipUntil
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, isEnabled, days, start, startAnchor, startOffset, startLook
        case ending, end, endAnchor, endOffset, endLook, fadeMinutes, skipUntil
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        days = try c.decodeIfPresent(Set<Int>.self, forKey: .days) ?? Set(1...7)
        start = try c.decodeIfPresent(Int.self, forKey: .start) ?? 18 * 60
        startAnchor = try c.decodeIfPresent(TimeAnchor.self, forKey: .startAnchor) ?? .fixed
        startOffset = try c.decodeIfPresent(Int.self, forKey: .startOffset) ?? 0
        startLook = try c.decodeIfPresent(Look.self, forKey: .startLook) ?? .colour(RGB(255, 160, 75), brightness: 80)
        ending = try c.decodeIfPresent(Ending.self, forKey: .ending) ?? .off
        end = try c.decodeIfPresent(Int.self, forKey: .end) ?? 23 * 60
        endAnchor = try c.decodeIfPresent(TimeAnchor.self, forKey: .endAnchor) ?? .fixed
        endOffset = try c.decodeIfPresent(Int.self, forKey: .endOffset) ?? 0
        endLook = try c.decodeIfPresent(Look.self, forKey: .endLook) ?? .colour(RGB(255, 130, 40), brightness: 20)
        fadeMinutes = try c.decodeIfPresent(Int.self, forKey: .fadeMinutes) ?? 0
        skipUntil = try c.decodeIfPresent(Date.self, forKey: .skipUntil)
    }

    struct Event: Equatable, Sendable {
        let date: Date
        /// nil turns the lights off.
        let look: Look?
        let automation: UUID
        let fadeDuration: TimeInterval

        init(date: Date, look: Look?, automation: UUID, fadeDuration: TimeInterval = 0) {
            self.date = date
            self.look = look
            self.automation = automation
            self.fadeDuration = fadeDuration
        }
    }

    /// Resolves the start minute-of-day on `day`, accounting for sunrise/sunset anchors if set.
    func resolvedStart(on day: Date = .now, location: SolarLocation? = nil, calendar: Calendar = .current) -> Int {
        resolve(anchor: startAnchor, fixed: start, offset: startOffset, on: day, location: location, calendar: calendar)
    }

    /// Resolves the end minute-of-day on `day`, accounting for sunrise/sunset anchors if set.
    func resolvedEnd(on day: Date = .now, location: SolarLocation? = nil, calendar: Calendar = .current) -> Int {
        resolve(anchor: endAnchor, fixed: end, offset: endOffset, on: day, location: location, calendar: calendar)
    }

    private func resolve(anchor: TimeAnchor, fixed: Int, offset: Int, on day: Date, location: SolarLocation?, calendar: Calendar) -> Int {
        guard anchor != .fixed else { return fixed }
        let loc = location ?? SolarLocation.load() ?? SolarLocation.presets[0]
        let base: Int? = switch anchor {
        case .fixed: fixed
        case .sunrise: SolarTime.sunrise(on: day, latitude: loc.latitude, longitude: loc.longitude, calendar: calendar)
        case .sunset: SolarTime.sunset(on: day, latitude: loc.latitude, longitude: loc.longitude, calendar: calendar)
        }
        let raw = (base ?? fixed) + offset
        let wrapped = raw % (24 * 60)
        return wrapped < 0 ? wrapped + 24 * 60 : wrapped
    }

    var endsNextDay: Bool {
        ending != .nothing && resolvedEnd() <= resolvedStart()
    }

    func endsNextDay(on day: Date, location: SolarLocation? = nil, calendar: Calendar = .current) -> Bool {
        ending != .nothing && resolvedEnd(on: day, location: location, calendar: calendar) <= resolvedStart(on: day, location: location, calendar: calendar)
    }

    var usesSolarAnchor: Bool {
        startAnchor != .fixed || (ending != .nothing && endAnchor != .fixed)
    }

    /// Events after `from`, up to and including `to`, in order.
    func events(after from: Date, through to: Date, calendar: Calendar = .current, location: SolarLocation? = nil) -> [Event] {
        guard isEnabled, from < to else { return [] }
        func date(_ minutes: Int, on day: Date) -> Date? {
            calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
        }
        let fade = TimeInterval(max(0, fadeMinutes) * 60)
        var events: [Event] = []
        // Begin two days early: an event today may belong to an automation that started yesterday.
        var day = calendar.date(byAdding: .day, value: -2, to: calendar.startOfDay(for: from))
        while let current = day, current <= to {
            let next = calendar.date(byAdding: .day, value: 1, to: current)
            if days.contains(calendar.component(.weekday, from: current)) {
                let startMins = resolvedStart(on: current, location: location, calendar: calendar)
                if let d = date(startMins, on: current) {
                    events.append(Event(date: d, look: startLook, automation: id, fadeDuration: fade))
                }
                if ending != .nothing {
                    let sameDayEnd = resolvedEnd(on: current, location: location, calendar: calendar)
                    let rollsOver = sameDayEnd <= startMins
                    if let endDay = rollsOver ? next : current {
                        let endMins = rollsOver ? resolvedEnd(on: endDay, location: location, calendar: calendar) : sameDayEnd
                        if let d = date(endMins, on: endDay) {
                            events.append(Event(date: d, look: ending == .off ? nil : endLook, automation: id, fadeDuration: fade))
                        }
                    }
                }
            }
            day = next
        }
        return events.filter { event in
            guard event.date > from && event.date <= to else { return false }
            if let skipUntil, event.date <= skipUntil { return false }
            return true
        }.sorted { $0.date < $1.date }
    }
}

extension [Automation] {
    private static var week: TimeInterval { 8 * 24 * 3600 }

    func nextEvent(after date: Date, calendar: Calendar = .current, location: SolarLocation? = nil) -> Automation.Event? {
        flatMap { $0.events(after: date, through: date + Self.week, calendar: calendar, location: location) }.min { $0.date < $1.date }
    }

    /// Moments in the next week when the next event, or the day it's described with, changes. Starts with `date`.
    func changeDates(from date: Date, calendar: Calendar = .current, location: SolarLocation? = nil) -> [Date] {
        let midnights = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: date)) }
        let events = flatMap { $0.events(after: date, through: midnights.last ?? date, calendar: calendar, location: location) }.map(\.date)
        return [date] + Set(midnights + events).sorted()
    }

    /// The latest event up to `date`, which decides how the lights should be at that moment.
    func lastEvent(through date: Date, since: Date? = nil, calendar: Calendar = .current, location: SolarLocation? = nil) -> Automation.Event? {
        flatMap { $0.events(after: since ?? date - Self.week, through: date, calendar: calendar, location: location) }.max { $0.date < $1.date }
    }
}

/// Waits for automation times and performs them while the app is running.
@MainActor
final class AutomationRunner {
    var automations: [Automation] = []

    private let perform: (Automation.Event) async -> Bool
    private let keepTrying: TimeInterval
    private var loop: Task<Void, Never>?
    private var checkedUntil = Date.now
    private var waiting: Automation.Event?

    /// After sleep, anything missed by more than this is left alone, so old events don't surprise anyone.
    private static let catchUp: TimeInterval = 3600

    /// `perform` returns false if the strip couldn't be reached; it's then retried for `keepTrying` seconds.
    init(keepTrying: TimeInterval, perform: @escaping (Automation.Event) async -> Bool) {
        self.keepTrying = keepTrying
        self.perform = perform
    }

    /// Only handles times from now on.
    func start() {
        checkedUntil = .now
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.check()
                // Short steps, rather than one long wait, also notice clock changes and waking from sleep.
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
        waiting = nil
    }

    func check(now: Date = .now) async {
        let since = max(checkedUntil, now - Self.catchUp)
        if let event = automations.lastEvent(through: now, since: since) { waiting = event }
        checkedUntil = now
        guard let event = waiting else { return }
        let isDone = await perform(event)
        if waiting == event, isDone || now.timeIntervalSince(firstTry(event, now)) >= keepTrying {
            waiting = nil
            firstTried = nil
        }
    }

    private var firstTried: (event: Automation.Event, date: Date)?

    private func firstTry(_ event: Automation.Event, _ now: Date) -> Date {
        if let firstTried, firstTried.event == event { return firstTried.date }
        firstTried = (event, now)
        return now
    }
}

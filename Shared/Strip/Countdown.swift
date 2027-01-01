import SwiftUI

/// The time left until something happens, as a clock that stops at zero.
enum Countdown {
    /// Every full second before `end`, so all countdowns on a screen change together.
    static func ticks(to end: Date) -> PeriodicTimelineSchedule { .init(from: end - 86400, by: 1) }

    static func text(to end: Date, from date: Date = .now) -> String {
        let left = Duration.seconds(max(0, end.timeIntervalSince(date).rounded()))
        return left.formatted(.time(pattern: left >= .seconds(3600) ? .hourMinuteSecond : .minuteSecond))
    }
}

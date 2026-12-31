import Foundation
import Testing
@testable import LumiMac

@MainActor
struct AutomationTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    private var evening: Automation {
        Automation(start: 18 * 60 + 30, startLook: .colour(RGB(255, 0, 0)), ending: .off, end: 23 * 60)
    }

    @Test func startsAndEndsOnTheDay() {
        let events = evening.events(after: date(19, 0), through: date(19, 23, 59), calendar: calendar)
        #expect(events.map(\.date) == [date(19, 18, 30), date(19, 23)])
        #expect(events[0].look == .colour(RGB(255, 0, 0)) && events[1].look == nil)
    }

    @Test func endAfterMidnightBelongsToTheDayBefore() {
        var late = evening
        late.days = [7] // Saturday; the 19th is one
        late.end = 60
        #expect(late.events(after: date(18, 0), through: date(21, 0), calendar: calendar).map(\.date) == [date(19, 18, 30), date(20, 1)])
        // Still found when looking only at Sunday.
        #expect([late].nextEvent(after: date(20, 0, 30), calendar: calendar)?.date == date(20, 1))
    }

    @Test func onlyChosenDays() {
        var weekdays = evening
        weekdays.days = [2, 3, 4, 5, 6]
        #expect([weekdays].nextEvent(after: date(19, 12), calendar: calendar)?.date == date(21, 18, 30))
    }

    @Test func disabledDoesNothing() {
        var off = evening
        off.isEnabled = false
        #expect([off].nextEvent(after: date(19, 12), calendar: calendar) == nil)
    }

    @Test func endingCanChangeTheLightOrLeaveIt() {
        var change = evening
        change.ending = .change
        change.endLook = .colour(RGB(0, 0, 255), brightness: 10)
        #expect([change].lastEvent(through: date(19, 23, 30), calendar: calendar)?.look == .colour(RGB(0, 0, 255), brightness: 10))
        change.ending = .nothing
        #expect([change].lastEvent(through: date(19, 23, 30), calendar: calendar)?.date == date(19, 18, 30))
    }

    @Test func keepsLocalTimeAcrossTheClockChange() {
        // Clocks go back on 25 October 2026 in Paris.
        let events = evening.events(after: date(24, 12, month: 10), through: date(26, 12, month: 10), calendar: calendar)
        #expect(events.map { calendar.component(.hour, from: $0.date) } == [18, 23, 18, 23])
    }

    @Test func solarSunsetAutomationAdaptsBySeasonAndOffset() throws {
        let paris = SolarLocation(name: "Paris", latitude: 48.8566, longitude: 2.3522)
        let winterSunset = try #require(SolarTime.sunset(on: date(21, 12, month: 12), latitude: paris.latitude, longitude: paris.longitude, calendar: calendar))
        let summerSunset = try #require(SolarTime.sunset(on: date(21, 12, month: 6), latitude: paris.latitude, longitude: paris.longitude, calendar: calendar))
        // Paris winter sunset is ~16:55; summer sunset is ~21:57.
        #expect(winterSunset > 16 * 60 && winterSunset < 18 * 60)
        #expect(summerSunset > 21 * 60 && summerSunset < 23 * 60)

        let auto = Automation(startAnchor: .sunset, startOffset: -30, ending: .off, end: 23 * 60, fadeMinutes: 15)
        let events = auto.events(after: date(21, 0, month: 12), through: date(21, 23, 59, month: 12), calendar: calendar, location: paris)
        #expect(events.count == 2)
        let startMins = calendar.component(.hour, from: events[0].date) * 60 + calendar.component(.minute, from: events[0].date)
        #expect(startMins == winterSunset - 30)
        #expect(events[0].fadeDuration == 900)
    }

    @Test func skipUntilSkipsOnlyNextOccurrence() {
        var skipped = evening
        skipped.skipUntil = date(19, 18, 30)
        let events = skipped.events(after: date(19, 0), through: date(20, 23, 59), calendar: calendar)
        // Dec 19 18:30 skipped; Dec 19 23:00 and Dec 20 18:30 still fire.
        #expect(events.first?.date == date(19, 23))
        #expect(events.contains { $0.date == date(20, 18, 30) })
    }

    @Test func circadianLightingIsCoolerAtNoonThanAtNight() {
        let paris = SolarLocation(name: "Paris", latitude: 48.8566, longitude: 2.3522)
        let noon = CircadianLighting.reading(at: date(19, 13, month: 6), location: paris, calendar: calendar)
        let night = CircadianLighting.reading(at: date(19, 23, month: 12), location: paris, calendar: calendar)
        #expect(noon.kelvin > 5500 && night.kelvin < 2500)
        #expect(noon.brightness > night.brightness)
    }

    @Test func runnerPerformsOnceAndRetriesWhenTheStripIsBusy() async {
        final class Log { var tries = 0; var reachable = false }
        let log = Log()
        let runner = AutomationRunner(keepTrying: 60) { _ in log.tries += 1; return log.reachable }
        // Two minutes from now, in the test machine's own time zone.
        let due = Calendar.current.date(byAdding: .minute, value: 2, to: .now)!
        let parts = Calendar.current.dateComponents([.hour, .minute], from: due)
        runner.automations = [Automation(start: parts.hour! * 60 + parts.minute!, ending: .nothing)]
        await runner.check(now: .now)
        #expect(log.tries == 0)
        await runner.check(now: due)
        await runner.check(now: due + 5)
        #expect(log.tries == 2)
        log.reachable = true
        await runner.check(now: due + 10)
        await runner.check(now: due + 15)
        #expect(log.tries == 3)
    }

    @Test func runnerGivesUpAfterAWhile() async {
        final class Log { var tries = 0 }
        let log = Log()
        let runner = AutomationRunner(keepTrying: 60) { _ in log.tries += 1; return false }
        let due = Calendar.current.date(byAdding: .minute, value: 2, to: .now)!
        let parts = Calendar.current.dateComponents([.hour, .minute], from: due)
        runner.automations = [Automation(start: parts.hour! * 60 + parts.minute!, ending: .nothing)]
        for seconds in stride(from: 0.0, through: 120, by: 10) { await runner.check(now: due + seconds) }
        #expect(log.tries == 7)
    }

    @Test func rightClickMenuHasTheQuickActions() {
        let titles = AppDelegate().makeMenu().items.map(\.title)
        #expect(titles.first == "Turn On Movie Mode" && titles.contains("Open at Login") && titles.last == "Quit Lumi")
    }

    @Test func solarTimesFallBackToANamedCity() {
        let day = date(19, 12)
        let sunset = Automation(startAnchor: .sunset)
        #expect(sunset.usesSolarAnchor)
        if SolarLocation.load() == nil {
            #expect(sunset.resolvedStart(on: day, calendar: calendar) == sunset.resolvedStart(on: day, location: .fallback, calendar: calendar))
        }
    }

    @Test func modesKeepTheirNameInThePanel() {
        let presets = Preset.builtIns
        var sunset = presets.first { $0.name == "Sunset" }!.look
        sunset.brightness = 20
        #expect(sunset.name(in: presets) == "Sunset")
    }
}

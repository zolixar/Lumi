import Foundation
import Testing
@testable import Lumi

struct SnapshotTests {
    private let sunset = Preset.builtIns.first { $0.name == "Sunset" }!

    @Test func namesWhatIsOn() {
        var snapshot = Snapshot()
        #expect(snapshot.title == "Off" && !snapshot.isLit)
        snapshot.light.look = sunset.look
        snapshot.light.isOn = true
        #expect(snapshot.title == "Sunset" && snapshot.isOn(sunset))
        snapshot.light.brightness = 12
        #expect(snapshot.title == "Sunset" && !snapshot.isOn(sunset))
        snapshot.light.colour = RGB(1, 2, 3)
        #expect(snapshot.title == "Custom colour")
        snapshot.light.look = .scene(.aurora)
        #expect(snapshot.title == "Aurora")
    }

    @Test func movieModeReplacesTheMode() {
        var snapshot = Snapshot()
        snapshot.light.look = sunset.look
        snapshot.light.isOn = true
        snapshot.isMovieOn = true
        #expect(snapshot.title == "Movie mode" && snapshot.isLit && !snapshot.isOn(sunset))
    }

    @Test func survivesSaving() throws {
        let end = Date.now.addingTimeInterval(1800)
        let snapshot = Snapshot(
            light: LightState(isOn: true),
            isMovieOn: true,
            problem: .init(text: "Can’t reach the strip", date: .now),
            sleepTimerEndsAt: end,
            macLiveColour: RGB(40, 120, 255)
        )
        #expect(try JSONDecoder().decode(Snapshot.self, from: JSONEncoder().encode(snapshot)) == snapshot)
    }

    @Test func loadsWhatAnOlderVersionSaved() throws {
        var old = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(Snapshot())) as? [String: Any])
        old["automations"] = nil
        old["sleepTimerEndsAt"] = nil
        old["macLiveColour"] = nil
        let decoded = try JSONDecoder().decode(Snapshot.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded.automations == nil && decoded.sleepTimerEndsAt == nil && decoded.macLiveColour == nil)
    }

    @Test func widgetRedrawsAtEachChange() throws {
        let calendar = Calendar.current
        let noon = try #require(calendar.date(bySettingHour: 12, minute: 0, second: 0, of: .now))
        let automations = [Automation()] // on at 18:00, off at 23:00
        let dates = automations.changeDates(from: noon)
        #expect(dates.prefix(4).map { calendar.component(.hour, from: $0) } == [12, 18, 23, 0])
        #expect(automations.nextEvent(after: dates[1])?.date == dates[2])
    }
}

import CoreTransferable
import Foundation
import Testing
@testable import Lumi

struct StripTests {
    private func hex(_ command: StripCommand, swap: Bool = false, calibration: RGBCalibration = .identity) -> String {
        command.packet(swapGreenBlue: swap, calibration: calibration).map { String(format: "%02x", $0) }.joined(separator: " ")
    }

    @Test func packetsVerifiedOnTheRealStrip() {
        #expect(hex(.power(true)) == "7e 00 04 01 00 00 00 00 ef")
        #expect(hex(.colour(RGB(255, 0, 0))) == "7e 00 05 03 ff 00 00 00 ef")
        #expect(hex(.power(false)) == "7e 00 04 00 00 00 00 00 ef")
    }

    @Test func documentedPackets() {
        #expect(hex(.colour(RGB(1, 2, 3))) == "7e 00 05 03 01 02 03 00 ef")
        #expect(hex(.colour(RGB(1, 2, 3)), swap: true) == "7e 00 05 03 01 03 02 00 ef")
        #expect(hex(.brightness(50)) == "7e 00 01 32 00 00 00 00 ef")
        #expect(hex(.brightness(400)) == "7e 00 01 64 00 00 00 00 ef")
        #expect(hex(.effect(0x87)) == "7e 00 03 87 03 00 00 00 ef")
        #expect(hex(.effectSpeed(9)) == "7e 00 02 09 00 00 00 00 ef")
    }

    @Test func hardwareClockAndTimerPackets() {
        #expect(hex(.syncTime(hour: 18, minute: 30, second: 5, weekday: 3)) == "7e 00 83 12 1e 05 03 00 ef")
        #expect(hex(.hardwareTimer(on: true, hour: 7, minute: 15, weekdayMask: 0x7f, enabled: true)) == "7e 00 82 07 0f 00 00 ff ef")
        #expect(hex(.hardwareTimer(on: false, hour: 23, minute: 0, weekdayMask: 0x1f, enabled: false)) == "7e 00 82 17 00 00 01 1f ef")
    }

    @Test func whiteBalanceCalibrationScalesChannels() {
        let cal = RGBCalibration(red: 1.0, green: 0.8, blue: 0.6)
        #expect(hex(.colour(RGB(200, 200, 200)), calibration: cal) == "7e 00 05 03 c8 a0 78 00 ef")
        #expect(RGBCalibration.identity.apply(to: RGB(12, 34, 56)) == RGB(12, 34, 56))
    }

    @Test func orangeAndYellowAreCorrectedOnlyOnOutput() {
        let orange = LightColour.orange.rgb, yellow = LightColour.yellow.rgb
        #expect(orange == RGB(255, 94, 0))
        #expect(yellow == RGB(255, 204, 0))
        #expect(hex(.colour(orange)) == "7e 00 05 03 ff 46 00 00 ef")
        #expect(hex(.colour(yellow)) == "7e 00 05 03 ff a0 00 00 ef")

        let gains = RGBCalibration(green: 0.8)
        #expect(hex(.colour(orange), swap: true, calibration: gains) == "7e 00 05 03 ff 00 38 00 ef")
        let raw = Data([0x7e, 0, 5, 3, 255, 94, 0, 0, 0xef])
        #expect(StripCommand.raw(raw).packet(swapGreenBlue: true, calibration: gains) == raw)
    }

    @Test func otherSwatchesKeepTheirExactOutput() {
        for swatch in Swatch.grid.joined() where swatch.name != "Orange" && swatch.name != "Yellow" {
            let c = swatch.rgb
            #expect(StripCommand.colour(c).packet() == Data([0x7e, 0, 5, 3, c.red, c.green, c.blue, 0, 0xef]))
        }
    }

    @Test func kelvinTemperatureWarmsAndCoolsNaturally() {
        let candle = RGB(kelvin: 1900)
        let neutral = RGB(kelvin: 5000)
        let ice = RGB(kelvin: 8500)
        #expect(candle.red > candle.green && candle.green > candle.blue)
        #expect(neutral.red > 200 && neutral.green > 200 && neutral.blue > 180)
        #expect(ice.blue >= ice.red)
    }

    @Test func ambientScenesSampleCleanlyAndMatchLooks() throws {
        for scene in AmbientScene.allCases {
            let s = scene.sample(at: 42.5, speed: 50)
            #expect(s.level >= 0.15 && s.level <= 1.0)
            let look = Look.scene(scene, speed: 60, brightness: 75)
            #expect(look.matches(Look.scene(scene, speed: 60, brightness: 75)))
            #expect(!look.matches(Look.scene(scene, speed: 40, brightness: 75)))
        }
        // Backwards compatibility: decoding an older Look JSON without "scene".
        let legacy = #"{"mode":"colour","colour":{"red":255,"green":0,"blue":0},"brightness":80,"effectCode":138,"effectSpeed":50}"#
        let decoded = try JSONDecoder().decode(Look.self, from: Data(legacy.utf8))
        #expect(decoded.mode == .colour && decoded.brightness == 80 && decoded.scene == .candlelight)
    }

    @Test func queueKeepsOnlyTheNewestOfEachKind() {
        var queue: [StripCommand] = []
        for command: StripCommand in [.power(true), .colour(RGB(1, 1, 1)), .brightness(10), .effect(0x87), .brightness(20)] {
            StripCommand.enqueue(command, in: &queue)
        }
        #expect(queue == [.power(true), .effect(0x87), .brightness(20)])
    }

    @Test func effectCodesCoverTheAnimatedRangeOnce() {
        #expect(StripEffect.all.map(\.code).sorted() == Array(0x87...0x9c))
    }

    @Test func stripNames() {
        #expect(StripController.isStrip(named: "ELK-BLEDOM   "))
        #expect(StripController.isStrip(named: "ELK-BLEDOM01"))
        #expect(!StripController.isStrip(named: "AirPods"))
        #expect(!StripController.isStrip(named: nil))
    }

    @Test func hueConversion() {
        #expect(RGB(hue: 0, saturation: 1) == RGB(255, 0, 0))
        #expect(RGB(hue: 120, saturation: 1) == RGB(0, 255, 0))
        #expect(RGB(hue: 240, saturation: 1) == RGB(0, 0, 255))
        #expect(RGB(hue: 200, saturation: 0) == RGB(255, 255, 255))
    }

    @Test func backupRoundTrip() throws {
        let customQuick = [Swatch.warmWhite.rgb, Swatch.hues[5].rgb, RGB(12, 34, 56)]
        let backup = LumiBackup(
            presets: Preset.builtIns,
            automations: [Automation(name: "Evening", startAnchor: .sunset, startOffset: -30, fadeMinutes: 15)],
            calibration: RGBCalibration(red: 1.0, green: 0.9, blue: 0.8),
            swapGreenBlue: true,
            solarLocation: SolarLocation.presets[1],
            quickColours: customQuick
        )
        let data = try LumiBackup.encode(backup)
        let decoded = try LumiBackup.decode(data)
        #expect(decoded.presets == backup.presets)
        #expect(decoded.automations == backup.automations)
        #expect(decoded.calibration == backup.calibration)
        #expect(decoded.swapGreenBlue == true)
        #expect(decoded.solarLocation == SolarLocation.presets[1])
        #expect(decoded.quickColours == customQuick)
    }

    @Test @MainActor func quickColourStorePersistsReordersAndResets() {
        let suite = "com.ameurelheni.lumi.tests.quickcolours.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = QuickColourStore(defaults: defaults)
        #expect(store.isDefault)
        #expect(store.colours == QuickColourStore.defaults)

        let amber = RGB(255, 160, 75)
        store.set(amber, at: 0)
        #expect(store.colours[0] == amber)
        #expect(!store.isDefault)

        let movedIndex = store.move(index: 0, offset: 1)
        #expect(movedIndex == 1 && store.colours[1] == amber)

        let afterRemove = store.remove(at: 7)
        #expect(store.colours.count == 7 && afterRemove == 6)
        #expect(store.canAdd)

        let added = store.append(RGB(10, 20, 30))
        #expect(added == 7 && store.colours.count == 8 && !store.canAdd)

        // Verify persistence across instances
        let reloaded = QuickColourStore(defaults: defaults)
        #expect(reloaded.colours == store.colours)

        store.resetToDefaults()
        #expect(store.isDefault)
    }

    @Test func looksAreNamedAfterTheModeTheyAre() {
        let presets = Preset.builtIns
        for preset in presets { #expect(preset.look.name(in: presets) == preset.name) }
        // Dimmed, a mode keeps its name, unless its colour has one of its own.
        for name in ["Relax", "Sunset", "Night", "Gaming"] {
            var look = presets.first { $0.name == name }!.look
            look.brightness = 33
            #expect(look.name(in: presets) == name)
        }
        #expect(Look.colour(RGB(255, 222, 170), brightness: 33).name(in: presets) == "Soft white")
        #expect(Look.effect(0x89).name(in: presets) == "Fade red, green, blue")
        #expect(Look.scene(.aurora).name(in: presets) == "Aurora")
        #expect(Look.colour(RGB(1, 2, 3)).name(in: presets) == Swatch.customName)
        #expect(Look.colour(RGB(255, 70, 30)).name(in: []) == Swatch.customName)
        #expect(Automation(ending: .change, endLook: presets[3].look).endingText(presets: presets).contains("Sunset"))
    }

    @Test func warmthIsReadBackFromWhites() throws {
        for kelvin in stride(from: 1800.0, through: 8500, by: 100) {
            let read = try #require(RGB(kelvin: kelvin).approximateKelvin)
            #expect(abs(read - kelvin) <= 150)
        }
        let dimmed = RGB(kelvin: 3000).blended(with: RGB(0, 0, 0), t: 0.5)
        #expect(abs(try #require(dimmed.approximateKelvin) - 3000) <= 200)
        for swatch in Swatch.whites { #expect(swatch.rgb.approximateKelvin != nil, "\(swatch.name)") }
        for swatch in Swatch.hues { #expect(swatch.rgb.approximateKelvin == nil, "\(swatch.name)") }
        #expect(RGB(0, 0, 0).approximateKelvin == nil)
        // The order of the whites holds, from candlelight to ice.
        let whites = Swatch.whites.compactMap(\.rgb.approximateKelvin)
        #expect(whites.first! < 2300 && whites.last! > 8000)
    }

    @Test func effectNamesAreShortAndDistinct() {
        let names = StripEffect.all.map(\.shortName)
        #expect(Set(names).count == names.count)
        #expect(names.contains("7-colour fade") && names.contains("Green pulse") && names.contains("Green blink"))
        #expect(StripEffect.with(code: 0x93).shortName == "Red/Blue fade")
    }

    @Test func citiesCoverTheWorldAndCanBeSearched() {
        let cities = SolarLocation.cities
        #expect(cities.count >= 40 && Set(cities.map(\.id)).count == cities.count)
        #expect(cities.allSatisfy { abs($0.location.latitude) <= 90 && abs($0.location.longitude) <= 180 })
        #expect(cities.contains { $0.location.name == "São Paulo" && $0.matches("sao paulo") })
        #expect(cities.filter { $0.matches("Saudi") }.count == 2)
        #expect(SolarLocation.fallback.name == "London")
        // No gap wider than two hours of sun.
        let longitudes = cities.map(\.location.longitude).sorted()
        #expect(zip(longitudes, longitudes.dropFirst()).allSatisfy { $1 - $0 <= 30 })
    }

    @Test func typedCoordinates() throws {
        let place = try #require(SolarLocation(latitude: " 48,86", longitude: "-2.35 "))
        #expect(place.latitude == 48.86 && place.longitude == -2.35)
        #expect(SolarLocation(latitude: "91", longitude: "0") == nil)
        #expect(SolarLocation(latitude: "0", longitude: "-181") == nil)
        #expect(SolarLocation(latitude: "north", longitude: "0") == nil)
        #expect(SolarLocation(latitude: "nan", longitude: "0") == nil)
    }

    @Test func stripIsKeptForTimersAndScenes() {
        let scene = LightState(isOn: true, mode: .scene), colour = LightState(isOn: true)
        #expect(Lights.needsStrip(sleepTimerEndsAt: nil, light: scene))
        #expect(Lights.needsStrip(sleepTimerEndsAt: .now + 60, light: colour))
        #expect(!Lights.needsStrip(sleepTimerEndsAt: nil, light: colour))
        #expect(!Lights.needsStrip(sleepTimerEndsAt: nil, light: LightState(isOn: false, mode: .scene)))
    }

    @Test func onlyLongTimersMoveToAReadyMac() {
        let now = Date.now
        #expect(Lights.minutesToHandOff(endsAt: now + 1790, isMacReady: true, now: now) == 30)
        #expect(Lights.minutesToHandOff(endsAt: now + 1790, isMacReady: false, now: now) == nil)
        #expect(Lights.minutesToHandOff(endsAt: now + 200, isMacReady: true, now: now) == nil)
        #expect(Lights.minutesToHandOff(endsAt: nil, isMacReady: true, now: now) == nil)
    }

    /// Sends to the simulator's stand-in strip, which writes down every packet.
    @Test @MainActor func cancellingTheSleepTimerMidFadeRestoresBrightness() async throws {
        let strip = StripController()
        try await strip.perform { $0.apply(.colour(RGB(255, 0, 0), brightness: 80)) }
        func sent() -> [Int] {
            strip.packetLog.reversed().filter { $0.hex.hasPrefix("7e 00 01") }.compactMap { Int($0.hex.split(separator: " ")[3], radix: 16) }
        }
        #expect(sent().last == 80)

        // A one-minute timer fades from the start.
        strip.startSleepTimer(minutes: 1)
        for _ in 0..<100 where sent().last! >= 80 { try await Task.sleep(for: .milliseconds(50)) }
        #expect(sent().last! < 80 && strip.light.brightness == 80)

        // Dimmed by hand meanwhile, the fade goes on from there instead of jumping back up.
        try await strip.perform { $0.setBrightness(40) }
        let count = sent().count
        for _ in 0..<100 where sent().count == count { try await Task.sleep(for: .milliseconds(50)) }
        #expect(sent().last! < 40)

        try await strip.perform { $0.cancelSleepTimer() }
        #expect(sent().last == 40 && strip.sleepTimerEndsAt == nil)

        // Switching off mid-fade mustn't brighten the strip first.
        strip.startSleepTimer(minutes: 1)
        try await Task.sleep(for: .seconds(1.8))
        strip.clearPacketLog()
        try await strip.perform { $0.setPower(false) }
        #expect(sent().isEmpty && strip.packetLog.first?.hex == "7e 00 04 00 00 00 00 00 ef")
    }

    @Test func onlyTheNewestChangesWaitForTheMac() {
        var outbox = MacOutbox()
        for percent in 1...50 { outbox.add(.brightness(percent)) }
        outbox.add(.colour(RGB(1, 2, 3)))
        outbox.add(.effect(0x8a))
        outbox.add(MovieSettingsPayload(brightness: 10, intensity: 20))
        outbox.add(MovieSettingsPayload(brightness: 30))
        #expect(outbox.next() == .light(.brightness(50)))
        #expect(outbox.next() == .light(.effect(0x8a)))
        #expect(outbox.next() == .settings(MovieSettingsPayload(brightness: 30, intensity: 20)))
        #expect(outbox.next() == nil)

        // A mode decides everything about the light, but not the timer.
        outbox.add(.sleepTimer(minutes: 30))
        outbox.add(.brightness(5))
        outbox.add(.power(false))
        outbox.add(.look(Preset.builtIns[0].look))
        #expect(outbox.commands == [.sleepTimer(minutes: 30), .look(Preset.builtIns[0].look)])
    }

    @Test func relayedChangesShowBeforeTheMacAnswers() {
        let off = LightState(isOn: false, colour: RGB(9, 9, 9), brightness: 70)
        #expect(off.after(.brightness(30)) == LightState(isOn: true, colour: RGB(9, 9, 9), brightness: 30))
        #expect(!off.after(.effectSpeed(20)).isOn && !off.after(.cancelSleepTimer).isOn)
        #expect(off.after(.scene(.aurora)).mode == .scene && off.after(.power(true)).isOn)
        let mode = Preset.builtIns[3].look
        #expect(off.after(.look(mode)).look == mode)
    }

    @Test func countdownReadsAsAClock() {
        let now = Date.now
        #expect(Lights.countdown(to: now + 65, from: now) == "1:05")
        #expect(Lights.countdown(to: now + 5400, from: now) == "1:30:00")
        #expect(Lights.countdown(to: now - 5, from: now) == "0:00")
    }

    @Test @MainActor func backupIsSharedAsJSON() async throws {
        let backup = LumiBackup(presets: Preset.builtIns, automations: [Automation(name: "Dusk", startAnchor: .sunset)],
                                calibration: .identity, swapGreenBlue: false, solarLocation: SolarLocation.fallback,
                                quickColours: QuickColourStore.defaults)
        #expect(LumiBackup.exportedContentTypes() == [.json])
        let data = try await backup.exported(as: .json)
        let restored = try await LumiBackup(importing: data, contentType: .json)
        #expect(restored.presets == backup.presets && restored.automations == backup.automations)
        #expect(restored.solarLocation == backup.solarLocation && restored.quickColours == backup.quickColours)
        #expect(try JSONSerialization.jsonObject(with: data) is [String: Any])
    }
}

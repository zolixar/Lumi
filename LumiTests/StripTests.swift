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
        let backup = LumiBackup(
            presets: Preset.builtIns,
            automations: [Automation(name: "Evening", startAnchor: .sunset, startOffset: -30, fadeMinutes: 15)],
            calibration: RGBCalibration(red: 1.0, green: 0.9, blue: 0.8),
            swapGreenBlue: true,
            solarLocation: SolarLocation.presets[1]
        )
        let data = try LumiBackup.encode(backup)
        let decoded = try LumiBackup.decode(data)
        #expect(decoded.presets == backup.presets)
        #expect(decoded.automations == backup.automations)
        #expect(decoded.calibration == backup.calibration)
        #expect(decoded.swapGreenBlue == true)
        #expect(decoded.solarLocation == SolarLocation.presets[1])
    }
}

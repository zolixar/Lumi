import Foundation
import Testing
@testable import LumiMac

struct PictureColourTests {
    /// Builds a BGRA picture from a function of position.
    private func colour(width: Int = 96, height: Int = 54, intensity: Double = 0,
                        zone: MovieSettingsPayload.SamplingZone = .fullFrame, _ pixel: (Int, Int) -> RGB) -> LinearColour {
        var bytes: [UInt8] = []
        for y in 0..<height { for x in 0..<width {
            let c = pixel(x, y)
            bytes += [c.blue, c.green, c.red, 255]
        } }
        return bytes.withUnsafeBytes {
            PictureColour.colour(of: $0, width: width, height: height, bytesPerRow: width * 4, intensity: intensity, zone: zone)
        }.deepened(intensity)
    }

    @Test func blackIsDark() {
        #expect(colour { _, _ in RGB(0, 0, 0) }.rgb == RGB(0, 0, 0))
    }

    @Test func whiteIsFullWhite() {
        #expect(colour { _, _ in RGB(255, 255, 255) }.rgb == RGB(255, 255, 255))
    }

    @Test func channelsAreNotSwapped() {
        #expect(colour { _, _ in RGB(255, 0, 0) }.rgb == RGB(255, 0, 0))
        #expect(colour { _, _ in RGB(0, 0, 255) }.rgb == RGB(0, 0, 255))
    }

    @Test func movieYellowScalesWithLevelAndLeavesThePreviewAlone() {
        let yellow = colour { _, _ in RGB(255, 255, 0) }.rgb
        #expect(yellow == RGB(255, 255, 0))
        #expect(StripCommand.colour(yellow).packet()[5] == 211)
        #expect(StripCommand.colour(RGB(128, 128, 0)).packet()[5] == 106)
    }

    @Test func extraYellowTrimStopsBeforeOrangeAndGreen() {
        #expect(StripCommand.colour(RGB(255, 170, 0)).packet()[5] == 138) // 40°
        #expect(StripCommand.colour(RGB(255, 187, 0)).packet()[5] == 149) // 44°
        #expect(StripCommand.colour(RGB(255, 204, 0)).packet()[5] == 160) // 48°
        #expect(StripCommand.colour(RGB(221, 255, 0)).packet()[5] == 240) // 68°
    }

    @Test func orangeToYellowFadeKeepsGreenIncreasing() {
        let greens = (0...255).map { StripCommand.colour(RGB(255, UInt8($0), 0)).packet()[5] }
        for (a, b) in zip(greens, greens.dropFirst()) {
            #expect(b >= a && Int(b) - Int(a) <= 1)
        }
    }

    @Test func letterboxDoesNotDimThePicture() {
        let full = colour { _, _ in RGB(40, 90, 160) }
        let boxed = colour { _, y in y < 7 || y >= 47 ? RGB(0, 0, 0) : RGB(40, 90, 160) }
        #expect(full.rgb == boxed.rgb)
    }

    @Test func vividSubjectBeatsGreySurroundings() {
        let result = colour { x, _ in x < 24 ? RGB(230, 60, 20) : RGB(90, 90, 90) }
        #expect(result.red > result.green * 3)
    }

    @Test func edgeSamplingEmphasizesMonitorPerimeter() {
        // Blue border around a bright red inner center: `.edges` should lean blue, `.fullFrame` has much more red.
        let frame: (Int, Int) -> RGB = { x, y in
            let inner = x >= 24 && x < 72 && y >= 13 && y < 41
            return inner ? RGB(255, 20, 20) : RGB(20, 90, 255)
        }
        let whole = colour(zone: .fullFrame, frame)
        let edges = colour(zone: .edges, frame)
        #expect(edges.blue > edges.red * 2)
        #expect(edges.blue / max(edges.red, 0.001) > whole.blue / max(whole.red, 0.001))
    }

    @Test func biasFloorLiftsBlackScenesWithoutAlteringBrightOnes() {
        let liftedBlack = LinearColour.black.withBiasFloor(0.10)
        #expect(liftedBlack.peak > 0.09 && liftedBlack.red >= liftedBlack.blue)
        let bright = LinearColour(red: 0.9, green: 0.2, blue: 0.1)
        #expect(bright.withBiasFloor(0.10) == bright)
    }

    @Test func adaptiveEasingReactsFasterToHardSceneCuts() {
        let start = LinearColour(red: 0.05, green: 0.1, blue: 0.9)
        let hardCut = LinearColour(red: 1.0, green: 0.4, blue: 0.0)
        let gentle = start.eased(toward: hardCut, elapsed: 1 / 15, response: 0.5, adaptive: false)
        let adaptive = start.eased(toward: hardCut, elapsed: 1 / 15, response: 0.5, adaptive: true)
        #expect(adaptive.red > gentle.red * 1.8)
    }

    private func saturation(_ c: LinearColour) -> Double { 1 - min(c.red, c.green, c.blue) / c.peak }

    @Test func intensityDeepensPaleScenesWithoutDimming() {
        let beige: (Int, Int) -> RGB = { _, _ in RGB(230, 218, 190) }
        let low = colour(intensity: 0, beige), middle = colour(intensity: 0.5, beige), high = colour(intensity: 1, beige)
        #expect(saturation(low) < saturation(middle) && saturation(middle) < saturation(high))
        #expect(abs(low.peak - high.peak) < 0.001)
        // Same hue: still warm, in the same channel order.
        #expect(high.red > high.green && high.green > high.blue)
    }

    @Test func intensityFollowsTheColourInAMostlyWhiteScene() {
        let scene: (Int, Int) -> RGB = { x, _ in x < 10 ? RGB(40, 90, 220) : RGB(245, 245, 245) }
        #expect(saturation(colour(intensity: 0, scene)) < 0.5)
        #expect(saturation(colour(intensity: 1, scene)) > 0.9)
    }

    @Test func trueGreyStaysNeutralAtFullIntensity() {
        #expect(colour(intensity: 1) { _, _ in RGB(255, 255, 255) }.rgb == RGB(255, 255, 255))
        let nearlyGrey = colour(intensity: 1) { _, _ in RGB(200, 200, 199) }
        #expect(saturation(nearlyGrey) < 0.1)
    }

    @Test func darkScenesStayDimButVisible() {
        let night = colour { _, _ in RGB(8, 14, 34) }
        #expect(night.peak > 0.08 && night.peak < 0.35)
    }

    @Test func easingSettlesWithoutOvershoot() {
        var shown = LinearColour.black
        let target = LinearColour(red: 1, green: 0.4, blue: 0)
        for _ in 0..<90 {
            let next = shown.eased(toward: target, elapsed: 1 / 15, response: 0.6)
            #expect(next.red >= shown.red && next.red <= target.red)
            shown = next
        }
        #expect(shown.rgb == target.rgb)
    }
}

import Foundation

struct RGB: Codable, Hashable, Sendable {
    var red: UInt8
    var green: UInt8
    var blue: UInt8

    init(_ red: UInt8, _ green: UInt8, _ blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Hue in degrees, saturation 0...1, always at full value: brightness is a separate command.
    init(hue: Double, saturation: Double) {
        func channel(_ n: Double) -> UInt8 {
            let k = (n + hue / 60).truncatingRemainder(dividingBy: 6)
            return UInt8(((1 - saturation * max(0, min(k, 4 - k, 1))) * 255).rounded())
        }
        self.init(channel(5), channel(3), channel(1))
    }
}

/// The 9-byte packets an ELK-BLEDOM controller accepts on characteristic FFF3.
/// Layout: 7e, filler, command ID, arguments padded with 00, ef.
enum StripCommand: Equatable, Sendable {
    case power(Bool)
    case colour(RGB)
    case brightness(Int)
    case effect(UInt8)
    case effectSpeed(Int)
    /// Sets the ELK-BLEDOM controller's internal clock (7e 00 83 hh mm ss ww 00 ef).
    case syncTime(hour: Int, minute: Int, second: Int, weekday: Int)
    /// Configures an on-chip ELK-BLEDOM hardware timer (7e 00 82 hh mm ss type mask ef).
    /// `weekdayMask` has bits 0..6 for Mon..Sun; bit 7 enables the schedule.
    case hardwareTimer(on: Bool, hour: Int, minute: Int, weekdayMask: UInt8, enabled: Bool)
    /// Arbitrary raw packet for Strip Lab testing.
    case raw(Data)

    func packet(swapGreenBlue: Bool = false, calibration: RGBCalibration = .identity) -> Data {
        if case .raw(let data) = self { return data }
        let body: [UInt8] = switch self {
        case .power(let on): [0x04, on ? 1 : 0]
        case .colour(let rawColour):
            {
                let c = calibration.apply(to: rawColour.correctedForStrip)
                return [0x05, 0x03, c.red, swapGreenBlue ? c.blue : c.green, swapGreenBlue ? c.green : c.blue]
            }()
        case .brightness(let value): [0x01, Self.percent(value)]
        case .effect(let code): [0x03, code, 0x03]
        case .effectSpeed(let value): [0x02, Self.percent(value)]
        case .syncTime(let hour, let minute, let second, let weekday):
            [0x83, UInt8(clamping: hour), UInt8(clamping: minute), UInt8(clamping: second), UInt8(clamping: weekday)]
        case .hardwareTimer(let on, let hour, let minute, let mask, let enabled):
            [0x82, UInt8(clamping: hour), UInt8(clamping: minute), 0x00, on ? 0x00 : 0x01, (mask & 0x7f) | (enabled ? 0x80 : 0x00)]
        case .raw: []
        }
        return Data([0x7e, 0x00] + body + Array(repeating: 0, count: max(0, 6 - body.count)) + [0xef])
    }

    var summary: String {
        switch self {
        case .power(let on): on ? "Power ON" : "Power OFF"
        case .colour(let c): "Colour \(c.hexString)"
        case .brightness(let v): "Brightness \(v)%"
        case .effect(let code): "Effect 0x\(String(format: "%02x", code))"
        case .effectSpeed(let v): "Speed \(v)%"
        case .syncTime(let h, let m, let s, let w): String(format: "Sync clock %02d:%02d:%02d (d%d)", h, m, s, w)
        case .hardwareTimer(let on, let h, let m, _, let enabled):
            String(format: "HW timer %@ %02d:%02d (%@)", on ? "ON" : "OFF", h, m, enabled ? "enabled" : "off")
        case .raw(let data): "Raw (\(data.count) B)"
        }
    }

    private static func percent(_ value: Int) -> UInt8 { UInt8(min(max(value, 0), 100)) }

    /// Commands in the same slot replace each other, so only the newest one needs sending.
    /// Returns nil for non-coalescable diagnostic/schedule commands.
    private var slot: Int? {
        switch self {
        case .power: 0
        case .colour, .effect: 1
        case .brightness: 2
        case .effectSpeed: 3
        case .syncTime, .hardwareTimer, .raw: nil
        }
    }

    /// Adds a command to a queue, dropping any unsent command it makes obsolete.
    static func enqueue(_ command: StripCommand, in queue: inout [StripCommand]) {
        if let slot = command.slot {
            queue.removeAll { $0.slot == slot }
        }
        queue.append(command)
    }
}

import Foundation

/// Changes waiting to be sent to the Mac. Dragging a slider makes far more of them than can be sent, so only the
/// newest of each kind is kept, as in the strip's own queue.
struct MacOutbox {
    enum Message: Equatable {
        case light(RelayLightCommand)
        case settings(MovieSettingsPayload)
    }

    private(set) var commands: [RelayLightCommand] = []
    private(set) var settings: MovieSettingsPayload?

    mutating func add(_ command: RelayLightCommand) {
        commands.removeAll { command.replaces($0) }
        commands.append(command)
    }

    /// Each update names only what changed, so they are merged.
    mutating func add(_ update: MovieSettingsPayload) {
        settings = settings?.updated(with: update) ?? update
    }

    mutating func next() -> Message? {
        if !commands.isEmpty { return .light(commands.removeFirst()) }
        defer { settings = nil }
        return settings.map(Message.settings)
    }
}

private extension RelayLightCommand {
    enum Kind { case power, picture, brightness, speed, sleepTimer }

    var kind: Kind {
        switch self {
        case .power: .power
        case .colour, .effect, .scene, .look: .picture
        case .brightness: .brightness
        case .effectSpeed: .speed
        case .sleepTimer, .cancelSleepTimer: .sleepTimer
        }
    }

    /// A whole look also says how bright and fast the light is, and turns it on.
    func replaces(_ older: RelayLightCommand) -> Bool {
        if case .look = self { return older.kind != .sleepTimer }
        return kind == older.kind
    }
}

extension MovieSettingsPayload {
    func updated(with update: MovieSettingsPayload) -> MovieSettingsPayload {
        MovieSettingsPayload(
            brightness: update.brightness ?? brightness,
            intensity: update.intensity ?? intensity,
            brightnessFloor: update.brightnessFloor ?? brightnessFloor,
            reaction: update.reaction ?? reaction,
            ending: update.ending ?? ending,
            samplingZone: update.samplingZone ?? samplingZone,
            displayID: update.displayID ?? displayID,
            isAudioReactive: update.isAudioReactive ?? isAudioReactive
        )
    }
}

extension LightState {
    /// How the light will be once the Mac has carried out `command`.
    func after(_ command: RelayLightCommand) -> LightState {
        var light = self
        switch command {
        case .power(let on):
            light.isOn = on
            return light
        case .effectSpeed(let speed):
            light.effectSpeed = min(max(speed, 0), 100)
            return light
        case .cancelSleepTimer:
            return light
        case .colour(let rgb):
            light.colour = rgb
            light.mode = .colour
        case .brightness(let percent):
            light.brightness = min(max(percent, 1), 100)
        case .effect(let code):
            light.effectCode = code
            light.mode = .effect
        case .scene(let scene):
            light.scene = scene
            light.colour = scene.colours[0]
            light.mode = .scene
        case .look(let look):
            light.look = look
        case .sleepTimer:
            break
        }
        light.isOn = true
        return light
    }
}

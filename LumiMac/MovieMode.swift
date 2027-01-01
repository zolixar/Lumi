import AppKit
import Observation
import os
import ServiceManagement

/// Follows a display (or system audio), provides direct Mac desk controls, relays commands from iPhone,
/// and runs automations. Holds Bluetooth only when actively needed so the iPhone can connect freely.
@MainActor @Observable
final class MovieMode {
    typealias Reaction = MovieSettingsPayload.Reaction
    typealias Ending = MovieSettingsPayload.Ending
    typealias SamplingZone = MovieSettingsPayload.SamplingZone

    struct Display: Identifiable, Hashable {
        let id: CGDirectDisplayID
        let name: String
    }

    static let shared = MovieMode()

    let strip = StripController.shared
    private(set) var isOn = false
    private(set) var needsPermission = false
    private(set) var captureFailed = false
    /// True if Movie Mode sees pure black frames for >5 seconds (common with HDCP/DRM streaming apps).
    private(set) var isScreenDark = false
    /// What the strip is showing now during Movie / Audio mode, for the panel and iPhone live preview.
    private(set) var live = RGB(0, 0, 0)
    private(set) var displays: [Display] = []
    private(set) var hasApprovedPhone = false
    private(set) var nextEvent: Automation.Event?
    private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
    private(set) var presets: [Preset] = Preset.builtIns
    private(set) var isPopoverOpen = false

    private(set) var displayID: CGDirectDisplayID {
        didSet { if displayID != oldValue { restartCapture = true } }
    }
    var reaction: Reaction { didSet { defaults.set(reaction.rawValue, forKey: "reaction") } }
    var ending: Ending { didSet { defaults.set(ending.rawValue, forKey: "ending") } }
    var samplingZone: SamplingZone {
        didSet {
            guard samplingZone != oldValue else { return }
            defaults.set(samplingZone.rawValue, forKey: "samplingZone")
            sampler.zone = samplingZone
        }
    }
    var isAudioReactive: Bool {
        didSet {
            guard isAudioReactive != oldValue else { return }
            defaults.set(isAudioReactive, forKey: "audioReactive")
            if isOn { restartCapture = true }
        }
    }
    /// 0 keeps the picture's own balance. Higher leans away from white, toward the scene's main colour.
    var intensity: Int {
        didSet {
            guard intensity != oldValue else { return }
            defaults.set(intensity, forKey: "intensity")
            sampler.intensity = Double(intensity) / 100
        }
    }
    /// Minimum bias glow (0...25%) on dark movie scenes so the room doesn't go pitch black.
    var brightnessFloor: Int {
        didSet {
            guard brightnessFloor != oldValue else { return }
            defaults.set(brightnessFloor, forKey: "brightnessFloor")
        }
    }
    var brightness: Int {
        didSet {
            guard brightness != oldValue else { return }
            defaults.set(brightness, forKey: "brightness")
            if isOn, strip.link == .connected { strip.streamBrightness(brightness) }
        }
    }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private let sampler = ScreenSampler()
    @ObservationIgnored private var listener: RemoteListener?
    @ObservationIgnored private var runner: AutomationRunner?
    /// An automation that came due during movie mode. It decides how the lights are left afterwards.
    @ObservationIgnored private var postponed: Automation.Event?
    @ObservationIgnored private var preMovieLight: LightState?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var popoverReleaseTask: Task<Void, Never>?
    @ObservationIgnored private var restartCapture = false
    @ObservationIgnored private let log = Logger(subsystem: LumiConfiguration.bundleID, category: "movie")

    /// About 15 colours a second: smooth to the eye, and well within what the controller keeps up with.
    private static let interval = 1.0 / 15

    private init() {
        reaction = defaults.string(forKey: "reaction").flatMap(Reaction.init) ?? .adaptive
        ending = defaults.string(forKey: "ending").flatMap(Ending.init) ?? .previous
        samplingZone = defaults.string(forKey: "samplingZone").flatMap(SamplingZone.init) ?? .edges
        isAudioReactive = defaults.bool(forKey: "audioReactive")
        brightness = defaults.object(forKey: "brightness") as? Int ?? 100
        intensity = defaults.object(forKey: "intensity") as? Int ?? 55
        brightnessFloor = defaults.object(forKey: "brightnessFloor") as? Int ?? 6
        presets = defaults.data(forKey: "syncedPresets").flatMap { try? JSONDecoder().decode([Preset].self, from: $0) } ?? Preset.builtIns
        displayID = CGMainDisplayID()
        sampler.intensity = Double(intensity) / 100
        sampler.zone = samplingZone
        refreshDisplays()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { MovieMode.shared.refreshDisplays() }
        }
    }

    private func refreshDisplays() {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        displays = NSScreen.screens.compactMap { screen in
            (screen.deviceDescription[key] as? CGDirectDisplayID).map { Display(id: $0, name: screen.localizedName) }
        }
        // The strip is behind a monitor, so prefer an external display over the Mac's own.
        let saved = defaults.string(forKey: "display")
        let preferred = displays.first { $0.name == saved }
            ?? displays.first { CGDisplayIsBuiltin($0.id) == 0 }
            ?? displays.first
        if let preferred, preferred.id != displayID {
            displayID = preferred.id
        }
    }

    /// Remembered by name, so the choice survives unplugging the display.
    func follow(_ id: CGDirectDisplayID) {
        displayID = id
        defaults.set(displays.first { $0.id == id }?.name, forKey: "display")
    }

    func start() {
        guard !isOn, loop == nil else { return }
        needsPermission = !CGPreflightScreenCaptureAccess()
        guard !needsPermission else {
            CGRequestScreenCaptureAccess()
            return
        }
        preMovieLight = strip.light
        isScreenDark = false
        isOn = true
        popoverReleaseTask?.cancel()
        strip.start()
        loop = Task { await run() }
    }

    var isRunning: Bool { loop != nil }

    func stop() async {
        isOn = false
        await loop?.value
        loop = nil
    }

    // MARK: Direct Mac Light Control & Popover Lifecycle

    var shouldHoldStrip: Bool {
        isRunning || isPopoverOpen || strip.sleepTimerEndsAt != nil || (strip.light.isOn && strip.light.mode == .scene)
    }

    func setPopoverOpen(_ open: Bool) {
        isPopoverOpen = open
        popoverReleaseTask?.cancel()
        if open {
            if !isRunning, strip.link != .connected { strip.start() }
        } else {
            scheduleReleaseIfIdle()
        }
    }

    private func scheduleReleaseIfIdle() {
        popoverReleaseTask?.cancel()
        guard !shouldHoldStrip else { return }
        popoverReleaseTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, let self, !self.shouldHoldStrip else { return }
            self.strip.disconnect()
        }
    }

    func toggleLights() async {
        if isOn {
            await stop()
            await performOneShot { $0.setPower(false) }
            return
        }
        let targetOn = !strip.light.isOn
        await performOneShot { $0.setPower(targetOn) }
    }

    /// Changes made while movie mode ends or the strip connects.
    struct WaitingChanges {
        /// Dragged, so each makes many changes, of which only the last matters.
        enum Slider { case brightness, speed }

        private var list: [(slider: Slider?, change: (StripController) -> Void)] = []
        var isEmpty: Bool { list.isEmpty }
        var count: Int { list.count }

        mutating func add(_ slider: Slider?, _ change: @escaping (StripController) -> Void) {
            if let slider { list.removeAll { $0.slider == slider } }
            list.append((slider, change))
        }

        mutating func takeAll() -> [(StripController) -> Void] {
            defer { list = [] }
            return list.map(\.change)
        }
    }

    @ObservationIgnored private var waiting = WaitingChanges()
    @ObservationIgnored private var waitingTask: Task<Void, Never>?

    func applyFromMac(_ slider: WaitingChanges.Slider? = nil, _ change: @escaping (StripController) -> Void) {
        if !isRunning, strip.link == .connected, waiting.isEmpty {
            change(strip)
            scheduleReleaseIfIdle()
            return
        }
        waiting.add(slider, change)
        guard waitingTask == nil else { return }
        waitingTask = Task {
            while !waiting.isEmpty {
                if isRunning { await stop() }
                // Taken only once the strip has connected, with everything that was changed meanwhile.
                let isDone = await performOneShot { strip in
                    for change in waiting.takeAll() { change(strip) }
                }
                if !isDone { _ = waiting.takeAll() }
            }
            waitingTask = nil
        }
    }

    /// Connects briefly, applies a one-shot light change, then releases the strip if nothing on Mac needs to hold it.
    @discardableResult
    func performOneShot(_ change: (StripController) -> Void) async -> Bool {
        defer { if !shouldHoldStrip { strip.disconnect() } }
        do {
            try await strip.perform(change)
            return true
        } catch {
            log.error("one-shot light change failed: \(error, privacy: .public)")
            return false
        }
    }

    // MARK: iPhone Link & Automations

    func listenForPhones() {
        let listener = RemoteListener(askOwner: { [weak self] name, answer in
            self?.askOwner(about: name, answer: answer)
        }, perform: { [weak self] request in
            await self?.perform(request) ?? MovieReply(status: .refused)
        }, currentState: { [weak self] in
            self?.makeReply() ?? MovieReply(status: .off)
        })
        listener.start()
        self.listener = listener

        let runner = AutomationRunner(keepTrying: 60) { [weak self] in await self?.run($0) ?? true }
        runner.automations = defaults.data(forKey: "automations")
            .flatMap { try? JSONDecoder().decode([Automation].self, from: $0) } ?? []
        runner.start()
        self.runner = runner
        nextEvent = runner.automations.nextEvent(after: .now)
        hasApprovedPhone = !listener.approvedPhones.isEmpty
    }

    func forgetPhones() {
        listener?.approvedPhones = [:]
        hasApprovedPhone = false
    }

    func setOpensAtLogin(_ opens: Bool) {
        do {
            if opens { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            log.error("open at login: \(error, privacy: .public)")
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// Runs one automation event. Returns false if the strip couldn't be reached.
    private func run(_ event: Automation.Event) async -> Bool {
        nextEvent = runner?.automations.nextEvent(after: .now)
        guard !isRunning else {
            postponed = event
            return true
        }
        do {
            if event.fadeDuration > 2 {
                try await strip.perform { $0.apply(event.look, fadeDuration: event.fadeDuration) }
                // Wait for the fade duration before freeing the strip (capped at 35 min).
                try? await Task.sleep(for: .seconds(min(event.fadeDuration + 2, 2100)))
            } else {
                try await strip.perform { Self.apply(event, to: $0) }
            }
            log.notice("automation done")
        } catch {
            log.error("automation failed: \(error, privacy: .public)")
            if !shouldHoldStrip { strip.disconnect() }
            return false
        }
        if !shouldHoldStrip { strip.disconnect() }
        return true
    }

    private static func apply(_ event: Automation.Event, to strip: StripController) {
        if let look = event.look { strip.apply(look) } else { strip.setPower(false) }
    }

    private var currentSettingsPayload: MovieSettingsPayload {
        MovieSettingsPayload(
            brightness: brightness,
            intensity: intensity,
            brightnessFloor: brightnessFloor,
            reaction: reaction,
            ending: ending,
            samplingZone: samplingZone,
            displayID: displayID,
            isAudioReactive: isAudioReactive
        )
    }

    private func makeReply() -> MovieReply {
        MovieReply(
            status: isOn ? .on : .off,
            light: strip.light,
            changedAt: strip.changedAt,
            movieSettings: currentSettingsPayload,
            liveColour: isOn ? live : nil,
            displays: displays.map { RemoteDisplay(id: $0.id, name: $0.name) },
            isScreenDark: isOn ? isScreenDark : nil,
            sleepTimerEndsAt: strip.sleepTimerEndsAt,
            isAudioReactive: isAudioReactive
        )
    }

    private func perform(_ request: MovieRequest) async -> MovieReply {
        switch request.action {
        case .status:
            break

        case .automations:
            guard let payload = request.payload, let list = try? JSONDecoder().decode([Automation].self, from: payload) else {
                return MovieReply(status: .refused)
            }
            runner?.automations = list
            defaults.set(payload, forKey: "automations")
            nextEvent = list.nextEvent(after: .now)
            log.notice("received \(list.count) automations")

        case .presets:
            guard let payload = request.payload, let list = try? JSONDecoder().decode([Preset].self, from: payload) else {
                return MovieReply(status: .refused)
            }
            presets = list
            defaults.set(payload, forKey: "syncedPresets")
            log.notice("received \(list.count) presets")

        case .movieSettings:
            guard let payload = request.payload,
                  let settings = try? JSONDecoder().decode(MovieSettingsPayload.self, from: payload) else {
                return MovieReply(status: .refused)
            }
            if let v = settings.brightness { brightness = min(max(v, 1), 100) }
            if let v = settings.intensity { intensity = min(max(v, 0), 100) }
            if let v = settings.brightnessFloor { brightnessFloor = min(max(v, 0), 25) }
            if let v = settings.reaction { reaction = v }
            if let v = settings.ending { ending = v }
            if let v = settings.samplingZone { samplingZone = v }
            if let v = settings.displayID, displays.contains(where: { $0.id == v }) { follow(v) }
            if let v = settings.isAudioReactive { isAudioReactive = v }

        case .syncConfig:
            guard let payload = request.payload,
                  let config = try? JSONDecoder().decode(SyncConfigPayload.self, from: payload) else {
                return MovieReply(status: .refused)
            }
            if let loc = config.solarLocation { SolarLocation.save(loc) }
            if let cal = config.calibration { strip.calibration = cal }
            if let swap = config.swapGreenBlue { strip.swapGreenBlue = swap }
            if let showSun = config.showFollowSun { MacTriggers.shared.showFollowSun = showSun }
            if let circ = config.circadianEnabled { MacTriggers.shared.circadianEnabled = MacTriggers.shared.showFollowSun && circ }
            if let quick = config.quickColours, !quick.isEmpty { QuickColourStore.shared.replaceAll(quick) }

        case .lightCommand:
            guard let payload = request.payload,
                  let command = try? JSONDecoder().decode(RelayLightCommand.self, from: payload) else {
                return MovieReply(status: .refused)
            }
            if isOn { await stop() }
            await performOneShot { strip in
                switch command {
                case .power(let on): strip.setPower(on)
                case .colour(let rgb): strip.setColour(rgb, animated: true)
                case .brightness(let b): strip.setBrightness(b)
                case .effect(let code): strip.setEffect(.with(code: code))
                case .effectSpeed(let s): strip.setEffectSpeed(s)
                case .scene(let scene): strip.setScene(scene)
                case .look(let look): strip.apply(look)
                case .sleepTimer(let minutes): strip.startSleepTimer(minutes: minutes)
                case .cancelSleepTimer: strip.cancelSleepTimer()
                }
            }

        case .off:
            await stop()

        case .on:
            if !isOn {
                await stop() // lets a previous session finish letting go of the strip
                start()
                if needsPermission { return MovieReply(status: .needsScreenPermission) }
            }
        }
        return makeReply()
    }

    private func askOwner(about name: String, answer: @escaping @MainActor (Bool) -> Void) {
        // Run from the run loop, not the main queue, so movie mode keeps going behind the alert.
        RunLoop.main.perform { [weak self] in
            MainActor.assumeIsolated {
                let alert = NSAlert()
                alert.messageText = "Let “\(name)” control your lights from this Mac?"
                alert.informativeText = "It will be able to control your strip, movie mode, and automations through this Mac. It can’t see your screen. Only allow this if you just asked for it on your iPhone."
                alert.addButton(withTitle: "Allow")
                alert.addButton(withTitle: "Don’t Allow")
                NSApp.activate()
                let allowed = alert.runModal() == .alertFirstButtonReturn
                answer(allowed)
                if allowed { self?.hasApprovedPhone = true }
            }
        }
    }

    // MARK: Following the screen (and optional system audio)

    private func run() async {
        // Without this, macOS slows the timer of an app that has no windows.
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                             reason: "Matching the light to the screen")
        defer { ProcessInfo.processInfo.endActivity(activity) }

        let clock = ContinuousClock()
        var shown = LinearColour.black
        var sent: RGB?
        var lastTick = clock.now
        var nextCaptureAttempt = clock.now
        var darkSince: ContinuousClock.Instant?
        var wasConnected = false

        while isOn {
            let now = clock.now
            if restartCapture || (!sampler.isRunning && now >= nextCaptureAttempt) {
                restartCapture = false
                nextCaptureAttempt = now + .seconds(3)
                do {
                    try await sampler.start(display: displayID, captureAudio: isAudioReactive)
                    captureFailed = false
                    log.notice("following display \(self.displayID) (audio: \(self.isAudioReactive))")
                } catch {
                    captureFailed = true
                    log.error("capture failed: \(error, privacy: .public)")
                }
            }

            let elapsed = (now - lastTick) / .seconds(1)
            lastTick = now

            let sampled = sampler.colour
            // Track sustained pure black frames to surface helpful DRM hint.
            if sampler.hasSeenFrame && sampled.peak < 0.002 {
                if darkSince == nil { darkSince = now }
                if let darkSince, (now - darkSince) >= .seconds(5) {
                    if !isScreenDark { isScreenDark = true }
                }
            } else {
                darkSince = nil
                if isScreenDark { isScreenDark = false }
            }

            var target = sampled.deepened(Double(intensity) / 100)
            if isAudioReactive {
                // Blend screen colour with gentle audio-energy pulse (clamped for comfort).
                let energy = sampler.audioEnergy
                let pulse = 0.55 + 0.45 * energy
                if target.peak < 0.05 && energy > 0.05 {
                    // Music playing on a dark screen: drift softly through warm violet/amber/cyan by time.
                    let hue = (Date.timeIntervalSinceReferenceDate * 18).truncatingRemainder(dividingBy: 360)
                    let c = RGB(hue: hue, saturation: 0.85)
                    target = LinearColour(red: Double(c.red) / 255 * pulse,
                                          green: Double(c.green) / 255 * pulse,
                                          blue: Double(c.blue) / 255 * pulse)
                } else {
                    target = LinearColour(red: min(1, target.red * pulse),
                                          green: min(1, target.green * pulse),
                                          blue: min(1, target.blue * pulse))
                }
            }

            if brightnessFloor > 0 {
                target = target.withBiasFloor(Double(brightnessFloor) / 100.0)
            }

            let response: Double = switch reaction {
            case .gentle: 0.6
            case .adaptive: 0.48
            case .quick: 0.12
            }
            shown = shown.eased(toward: target, elapsed: elapsed, response: response, adaptive: reaction == .adaptive)
            let colour = shown.rgb
            if colour != live { live = colour }

            let isConnected = strip.link == .connected
            if isConnected, !wasConnected {
                strip.streamPower(true)
                strip.streamBrightness(brightness)
                sent = nil
            }
            wasConnected = isConnected
            if isConnected, colour != sent {
                strip.stream(colour)
                sent = colour
            }
            try? await Task.sleep(for: .seconds(Self.interval))
        }

        await sampler.stop()
        live = RGB(0, 0, 0)
        captureFailed = false
        isScreenDark = false
        let savedLook = preMovieLight
        preMovieLight = nil

        if strip.link == .connected {
            let event = postponed
            try? await strip.perform { controller in
                if let event { return Self.apply(event, to: controller) }
                switch ending {
                case .previous:
                    if let savedLook {
                        if savedLook.isOn { controller.apply(savedLook.look) } else { controller.setPower(false) }
                    } else {
                        controller.setColour(Swatch.softWhite.rgb)
                    }
                case .softWhite:
                    controller.apply(.colour(Swatch.softWhite.rgb, brightness: savedLook?.brightness ?? 85))
                case .off:
                    controller.setPower(false)
                }
            }
        }
        postponed = nil
        if !shouldHoldStrip { strip.disconnect() }
        log.notice("stopped")
    }
}

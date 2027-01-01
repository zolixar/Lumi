import CoreBluetooth
import Observation
import os

enum StripError: Error, CustomLocalizedStringResourceConvertible {
    case bluetoothOff, notAllowed, notFound

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .bluetoothOff: "Bluetooth is off. Turn it on, then try again."
        case .notAllowed: "Lumi can’t use Bluetooth yet. Open Lumi and allow it."
        case .notFound: "Lumi can’t reach the strip. Check that it’s plugged in, nearby, and not connected to duoCo Strip."
        }
    }
}

/// Owns the Bluetooth connection. The app and the Siri intents share one instance.
@MainActor @Observable
final class StripController: NSObject {
    static let shared = StripController()

    enum Link: Equatable {
        case searching, notFound, connected, disconnected, bluetoothOff, notAllowed
    }

    struct DiscoveredStrip: Identifiable, Hashable, Sendable {
        let id: UUID
        let name: String
        var rssi: Int
    }

    struct PacketEntry: Identifiable, Equatable, Sendable {
        let id = UUID()
        let date: Date
        let hex: String
        let summary: String
    }

    private(set) var link = Link.searching
    private(set) var light = LightState.load()
    /// After disconnecting: another app on this device still holds the strip, so nothing else can reach it.
    private(set) var isHeldByAnotherApp = false
    private(set) var connectedStripName: String?
    private(set) var rssi: Int?
    private(set) var discoveredStrips: [DiscoveredStrip] = []
    private(set) var isScanningAll = false
    private(set) var packetLog: [PacketEntry] = []

    /// Active sleep timer countdown (nil when off).
    private(set) var sleepTimerEndsAt: Date?
    private(set) var sleepTimerTotal: TimeInterval = 0

    /// When `light` last changed, to tell which device knows best.
    private(set) var changedAt = UserDefaults.standard.object(forKey: "lightChangedAt") as? Date ?? .distantPast
    /// Let go of the strip while the app is in the background, as opposed to the user disconnecting.
    private(set) var isPaused = false

    var swapGreenBlue = UserDefaults.standard.bool(forKey: "swapGreenBlue") {
        didSet {
            UserDefaults.standard.set(swapGreenBlue, forKey: "swapGreenBlue")
            if light.isOn, light.mode == .colour { send(.colour(light.colour)) }
        }
    }

    var calibration = RGBCalibration.load() {
        didSet {
            guard calibration != oldValue else { return }
            calibration.save()
            if light.isOn, light.mode == .colour { send(.colour(light.colour)) }
        }
    }

    var smoothTransitions: Bool = (UserDefaults.standard.object(forKey: "smoothTransitions") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(smoothTransitions, forKey: "smoothTransitions") }
    }

    var savedStripID: UUID? {
        UserDefaults.standard.string(forKey: Self.savedStripKey).flatMap(UUID.init)
    }

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var peripheral: CBPeripheral?
    @ObservationIgnored private var lightCharacteristic: CBCharacteristic?
    @ObservationIgnored private var discoveredPeripherals: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var queue: [StripCommand] = []
    @ObservationIgnored private var sender: Task<Void, Never>?
    @ObservationIgnored private var searchTimeout: Task<Void, Never>?
    @ObservationIgnored private var transitionTask: Task<Void, Never>?
    @ObservationIgnored private var sceneTask: Task<Void, Never>?
    @ObservationIgnored private var sleepTask: Task<Void, Never>?
    /// The last minutes of the sleep timer: the strip is dimmer than `light` says.
    @ObservationIgnored private var isFadingToSleep = false
    @ObservationIgnored private var fadeTask: Task<Void, Never>?
    @ObservationIgnored private let log = Logger(subsystem: LumiConfiguration.bundleID, category: "strip")

    private static let lightingService = CBUUID(string: "FFF0")
    private static let writeCharacteristic = CBUUID(string: "FFF3")
    private static let savedStripKey = "stripIdentifier"
    private static let packetGap = Duration.milliseconds(40)

    nonisolated static func isStrip(named name: String?) -> Bool {
        name?.trimmingCharacters(in: .whitespaces).uppercased().hasPrefix("ELK-BLEDOM") ?? false
    }

    // MARK: Connection

    /// Safe to call repeatedly. Creating the central is what triggers the Bluetooth permission prompt.
    func start() {
        isPaused = false
        #if targetEnvironment(simulator)
        simulateSearch()
        #else
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main)
        } else if link != .connected {
            search()
        }
        #endif
    }

    /// `rescan` also looks for strips other than the remembered one.
    func search(rescan: Bool = false) {
        #if targetEnvironment(simulator)
        simulateSearch()
        #else
        guard let central, central.state == .poweredOn else { return }
        link = .searching
        isHeldByAnotherApp = false
        searchTimeout?.cancel()
        searchTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled, let self, self.link == .searching else { return }
            self.link = .notFound
        }

        // A remembered strip connects without scanning, which is what makes Siri work in the background.
        // The request stays pending, so the strip also reconnects when it comes back into range.
        if let saved = savedStripID,
           let known = central.retrievePeripherals(withIdentifiers: [saved]).first {
            connect(known)
            if !rescan { return }
        } else if let inUse = central.retrieveConnectedPeripherals(withServices: [Self.lightingService])
            .first(where: { Self.isStrip(named: $0.name) }) {
            connect(inUse)
            return
        }
        // No service filter: the strip only advertises the standard HID service, not FFF0.
        central.scanForPeripherals(withServices: nil)
        #endif
    }

    /// Scans for all nearby ELK-BLEDOM strips so the user can pick one in Settings.
    func scanForStrips() {
        #if targetEnvironment(simulator)
        isScanningAll = true
        discoveredStrips = [
            DiscoveredStrip(id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!, name: "ELK-BLEDOM (Monitor)", rssi: -48),
            DiscoveredStrip(id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!, name: "ELK-BLEDOM02 (Desk)", rssi: -64),
        ]
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            isScanningAll = false
        }
        #else
        guard let central, central.state == .poweredOn else { return }
        discoveredStrips = []
        isScanningAll = true
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard let self, self.isScanningAll else { return }
            self.isScanningAll = false
            if self.link == .connected { central.stopScan() }
        }
        #endif
    }

    func selectStrip(_ id: UUID) {
        UserDefaults.standard.set(id.uuidString, forKey: Self.savedStripKey)
        #if targetEnvironment(simulator)
        if let found = discoveredStrips.first(where: { $0.id == id }) {
            connectedStripName = found.name
            rssi = found.rssi
        }
        link = .connected
        #else
        isScanningAll = false
        central?.stopScan()
        if let found = discoveredPeripherals[id] {
            connect(found)
        } else {
            search(rescan: true)
        }
        #endif
    }

    func forgetStrip() {
        UserDefaults.standard.removeObject(forKey: Self.savedStripKey)
        disconnect()
        search(rescan: true)
    }

    func readRSSI() {
        #if targetEnvironment(simulator)
        rssi = -52
        #else
        peripheral?.readRSSI()
        #endif
    }

    /// Frees the strip, which accepts one connection at a time, for another app.
    func disconnect() {
        stopDynamicLoops()
        link = .disconnected
        isPaused = false
        rssi = nil
        queue.removeAll()
        searchTimeout?.cancel()
        lightCharacteristic = nil
        central?.stopScan()
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        peripheral = nil

        // Apps share one Bluetooth link per device, and it only drops once every app lets go.
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard link == .disconnected, let central, central.state == .poweredOn else { return }
            isHeldByAnotherApp = central.retrieveConnectedPeripherals(withServices: [Self.lightingService])
                .contains { Self.isStrip(named: $0.name) }
            log.notice("freed the strip: \(!self.isHeldByAnotherApp)")
        }
    }

    /// Frees the strip for other devices until `start` is called again.
    func pause() {
        guard link != .disconnected else { return }
        disconnect()
        isPaused = true
    }

    private func connect(_ found: CBPeripheral) {
        if let peripheral, peripheral !== found { central?.cancelPeripheralConnection(peripheral) }
        peripheral = found
        found.delegate = self
        central?.connect(found)
    }

    private func becameReady() {
        searchTimeout?.cancel()
        link = .connected
        if connectedStripName == nil { connectedStripName = peripheral?.name ?? "ELK-BLEDOM" }
        readRSSI()
        drain()
        if light.isOn, light.mode == .scene { startSceneLoop() }
    }

    // MARK: Controls

    func setPower(_ on: Bool) {
        cancelTransitionsAndFades()
        // Before the timer is cancelled, which would otherwise brighten the strip for a moment.
        light.isOn = on
        if !on {
            stopSceneLoop()
            cancelSleepTimer()
        }
        remember()
        send(.power(on))
        guard on else { return }
        // Another app may have changed the strip since, so restate what Lumi shows.
        switch light.mode {
        case .colour:
            send(.colour(light.colour))
            send(.brightness(light.brightness))
        case .effect:
            send(.effect(light.effectCode))
            send(.effectSpeed(light.effectSpeed))
            send(.brightness(light.brightness))
        case .scene:
            send(.brightness(light.brightness))
            send(.colour(light.scene.streamedRGB(at: Date.timeIntervalSinceReferenceDate, speed: light.effectSpeed)))
            startSceneLoop()
        }
    }

    func apply(_ look: Look) {
        light.look = look
        setPower(true)
    }

    /// Applies a look (or turns off when nil) over `fadeDuration` seconds for gradual sunrise/sunset automations.
    func apply(_ look: Look?, fadeDuration: TimeInterval) {
        guard fadeDuration > 2, link == .connected else {
            if let look { apply(look) } else { setPower(false) }
            return
        }
        cancelTransitionsAndFades()
        stopSceneLoop()

        let startIsOn = light.isOn
        let startBrightness = startIsOn ? light.brightness : 1
        let startColour = light.colour

        fadeTask = Task { [weak self] in
            guard let self else { return }
            let steps = min(max(Int(fadeDuration / 1.5), 10), 180)
            let stepGap = fadeDuration / Double(steps)

            if let target = look {
                if !startIsOn {
                    self.light.isOn = true
                    self.send(.power(true))
                    self.send(.brightness(1))
                }
                if target.mode == .colour {
                    self.light.mode = .colour
                    for step in 1...steps {
                        guard !Task.isCancelled, self.link == .connected else { return }
                        let t = Double(step) / Double(steps)
                        let c = startIsOn ? startColour.blended(with: target.colour, t: t) : target.colour
                        let b = max(1, Int((Double(startBrightness) + Double(target.brightness - startBrightness) * t).rounded()))
                        self.light.colour = c
                        self.light.brightness = b
                        self.send(.colour(c))
                        self.send(.brightness(b))
                        try? await Task.sleep(for: .seconds(stepGap))
                    }
                    self.apply(target)
                } else {
                    self.apply(Look(mode: target.mode, colour: target.colour, brightness: startBrightness,
                                    effectCode: target.effectCode, effectSpeed: target.effectSpeed, scene: target.scene))
                    for step in 1...steps {
                        guard !Task.isCancelled, self.link == .connected else { return }
                        let t = Double(step) / Double(steps)
                        let b = max(1, Int((Double(startBrightness) + Double(target.brightness - startBrightness) * t).rounded()))
                        self.light.brightness = b
                        self.send(.brightness(b))
                        try? await Task.sleep(for: .seconds(stepGap))
                    }
                    self.remember()
                }
            } else {
                // Fade down to off, preserving original brightness so the next power-on feels natural.
                let originalBrightness = self.light.brightness
                for step in 1...steps {
                    guard !Task.isCancelled, self.link == .connected else { return }
                    let t = Double(step) / Double(steps)
                    let b = max(1, Int((Double(originalBrightness) * (1 - t)).rounded()))
                    self.send(.brightness(b))
                    try? await Task.sleep(for: .seconds(stepGap))
                }
                guard !Task.isCancelled else { return }
                self.light.brightness = originalBrightness
                self.setPower(false)
            }
        }
    }

    /// Takes over what another device last did to the strip, without sending anything.
    func adopt(_ other: LightState, changedAt date: Date) {
        guard date > changedAt else { return }
        // Off says nothing about which look to come back to, so keep this device's own.
        if other.isOn { light = other } else { light.isOn = false }
        light.save()
        changedAt = date
        UserDefaults.standard.set(date, forKey: "lightChangedAt")
    }

    /// Shows a light that another device is about to set. `adopt` follows with what it really did.
    func expect(_ other: LightState) {
        if light != other { light = other }
    }

    private func remember() {
        light.save()
        changedAt = .now
        UserDefaults.standard.set(changedAt, forKey: "lightChangedAt")
    }

    func setColour(_ colour: RGB, animated: Bool = false) {
        cancelTransitionsAndFades()
        stopSceneLoop()
        let wasOn = light.isOn
        let previousColour = light.colour
        let leavingEffect = light.mode != .colour
        light.colour = colour
        light.mode = .colour
        if !wasOn {
            setPower(true)
            return
        }
        if animated, smoothTransitions, !leavingEffect, previousColour != colour, link == .connected {
            remember()
            transitionTask = Task { [weak self] in
                let steps = 5
                for i in 1...steps {
                    guard !Task.isCancelled, let self, self.link == .connected else { return }
                    let t = Double(i) / Double(steps)
                    self.send(.colour(previousColour.blended(with: colour, t: t)))
                    if i < steps { try? await Task.sleep(for: .milliseconds(42)) }
                }
            }
        } else {
            send(.colour(colour))
            // In case the controller ignored brightness during the effect.
            if leavingEffect { send(.brightness(light.brightness)) }
            remember()
        }
    }

    func setBrightness(_ percent: Int) {
        fadeTask?.cancel()
        light.brightness = min(max(percent, 1), 100)
        if !light.isOn {
            setPower(true)
            return
        }
        send(.brightness(light.brightness))
        remember()
    }

    func setEffect(_ effect: StripEffect) {
        cancelTransitionsAndFades()
        stopSceneLoop()
        light.effectCode = effect.code
        light.mode = .effect
        if !light.isOn {
            setPower(true)
            return
        }
        send(.effect(effect.code))
        send(.effectSpeed(light.effectSpeed))
        send(.brightness(light.brightness))
        remember()
    }

    func setScene(_ scene: AmbientScene) {
        cancelTransitionsAndFades()
        light.scene = scene
        light.colour = scene.colours[0]
        light.mode = .scene
        if !light.isOn {
            setPower(true)
            return
        }
        send(.brightness(light.brightness))
        send(.colour(scene.streamedRGB(at: Date.timeIntervalSinceReferenceDate, speed: light.effectSpeed)))
        remember()
        startSceneLoop()
    }

    func setEffectSpeed(_ percent: Int) {
        light.effectSpeed = min(max(percent, 0), 100)
        if light.isOn, light.mode == .effect { send(.effectSpeed(light.effectSpeed)) }
        remember()
    }

    /// Sends a colour without remembering it, for movie mode's and scene's constant updates.
    func stream(_ colour: RGB) {
        send(.colour(colour))
    }

    /// Sends brightness without overwriting the user's remembered brightness (used by Movie Mode).
    func streamBrightness(_ percent: Int) {
        send(.brightness(min(max(percent, 1), 100)))
    }

    /// Sends power without changing the user's remembered look (used by Movie Mode startup).
    func streamPower(_ on: Bool) {
        send(.power(on))
    }

    // MARK: Sleep Timer

    func startSleepTimer(minutes: Int) {
        cancelSleepTimer()
        guard minutes > 0 else { return }
        if !light.isOn { setPower(true) }
        let total = TimeInterval(minutes * 60)
        let endsAt = Date.now.addingTimeInterval(total)
        sleepTimerTotal = total
        sleepTimerEndsAt = endsAt

        sleepTask = Task { [weak self] in
            // Fade smoothly over the final 2 minutes (or the entire timer if shorter).
            let fadeWindow = min(total, 120.0)
            let fadeStart = endsAt.addingTimeInterval(-fadeWindow)
            let waitUntilFade = fadeStart.timeIntervalSinceNow
            if waitUntilFade > 0 {
                try? await Task.sleep(for: .seconds(waitUntilFade))
            }
            guard !Task.isCancelled, let self else { return }

            while !Task.isCancelled {
                let remaining = endsAt.timeIntervalSinceNow
                if remaining <= 0 { break }
                let progress = 1.0 - min(max(remaining / fadeWindow, 0), 1)
                // Read each time, so the fade starts from the brightness now, not from when the timer was set.
                let dimmed = max(1, Int((Double(self.light.brightness) * (1.0 - progress)).rounded()))
                self.isFadingToSleep = true
                if self.link == .connected { self.streamBrightness(dimmed) }
                try? await Task.sleep(for: .seconds(1.5))
            }
            guard !Task.isCancelled else { return }
            self.sleepTimerEndsAt = nil
            self.sleepTimerTotal = 0
            self.isFadingToSleep = false
            // The fade never touched `light.brightness`, so the lights come back on as bright as they were.
            self.setPower(false)
        }
    }

    func cancelSleepTimer() {
        sleepTask?.cancel()
        sleepTask = nil
        sleepTimerEndsAt = nil
        sleepTimerTotal = 0
        guard isFadingToSleep else { return }
        isFadingToSleep = false
        if light.isOn { send(.brightness(light.brightness)) }
    }

    // MARK: Organic Scene Loop

    private func startSceneLoop() {
        stopSceneLoop()
        guard link == .connected, light.isOn, light.mode == .scene else { return }
        sceneTask = Task { [weak self] in
            var lastSent: RGB?
            while !Task.isCancelled, let self, self.link == .connected, self.light.isOn, self.light.mode == .scene {
                let rgb = self.light.scene.streamedRGB(at: Date.timeIntervalSinceReferenceDate, speed: self.light.effectSpeed)
                if rgb != lastSent {
                    self.stream(rgb)
                    lastSent = rgb
                }
                try? await Task.sleep(for: .milliseconds(67))
            }
        }
    }

    private func stopSceneLoop() {
        sceneTask?.cancel()
        sceneTask = nil
    }

    private func cancelTransitionsAndFades() {
        transitionTask?.cancel()
        transitionTask = nil
        fadeTask?.cancel()
        fadeTask = nil
    }

    private func stopDynamicLoops() {
        cancelTransitionsAndFades()
        stopSceneLoop()
    }

    // MARK: Strip Lab / Hardware Probing

    func sendRawPacket(_ data: Data) {
        guard !data.isEmpty else { return }
        send(.raw(data))
    }

    func syncHardwareClock(date: Date = .now, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.hour, .minute, .second, .weekday], from: date)
        // ELK-BLEDOM weekday convention: Monday = 1 ... Sunday = 7.
        let appleWeekday = parts.weekday ?? 2
        let elkWeekday = appleWeekday == 1 ? 7 : appleWeekday - 1
        send(.syncTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0, second: parts.second ?? 0, weekday: elkWeekday))
    }

    func setHardwareTimer(on: Bool, hour: Int, minute: Int, days: Set<Int>, enabled: Bool) {
        // Convert Calendar weekdays (1=Sun, 2=Mon..7=Sat) to ELK-BLEDOM bitmask (bit 0=Mon..bit 6=Sun).
        var mask: UInt8 = 0
        for day in days {
            let bit = day == 1 ? 6 : (day - 2)
            if bit >= 0 && bit < 7 { mask |= (1 << bit) }
        }
        send(.hardwareTimer(on: on, hour: hour, minute: minute, weekdayMask: mask, enabled: enabled))
    }

    func clearPacketLog() {
        packetLog.removeAll()
    }

    // MARK: Siri & Background

    /// Connects if needed, applies the change, and returns once every packet has left the phone.
    func perform(_ change: (StripController) -> Void) async throws {
        try await waitUntilConnected()
        change(self)
        while let sender { await sender.value }
        guard link == .connected, queue.isEmpty else { throw StripError.notFound }
        // Writes have no response; give the radio a moment before iOS suspends the app.
        try await Task.sleep(for: .milliseconds(200))
    }

    private func waitUntilConnected() async throws {
        if link != .connected { start() }
        let deadline = ContinuousClock.now + .seconds(12)
        while ContinuousClock.now < deadline {
            switch link {
            case .connected: return
            case .bluetoothOff: throw StripError.bluetoothOff
            case .notAllowed: throw StripError.notAllowed
            case .notFound: throw StripError.notFound
            case .searching, .disconnected: try await Task.sleep(for: .milliseconds(50))
            }
        }
        throw StripError.notFound
    }

    // MARK: Sending

    private func send(_ command: StripCommand) {
        guard link == .connected else { return }
        StripCommand.enqueue(command, in: &queue)
        drain()
    }

    /// Sends queued packets one at a time with a short gap, so dragging can't flood the controller.
    private func drain() {
        guard sender == nil, !queue.isEmpty else { return }
        sender = Task {
            while link == .connected, !queue.isEmpty {
                if canWrite {
                    let command = queue.removeFirst()
                    let data = command.packet(swapGreenBlue: swapGreenBlue, calibration: calibration)
                    write(data, summary: command.summary)
                }
                try? await Task.sleep(for: Self.packetGap)
            }
            sender = nil
        }
    }

    private func recordPacket(_ packet: Data, summary: String) {
        let hex = packet.map { String(format: "%02x", $0) }.joined(separator: " ")
        log.notice("write \(hex, privacy: .public)")
        packetLog.insert(PacketEntry(date: .now, hex: hex, summary: summary), at: 0)
        if packetLog.count > 40 { packetLog.removeLast(packetLog.count - 40) }
    }

    #if targetEnvironment(simulator)
    // The simulator has no Bluetooth: stand in for the strip and log each packet instead.
    private var canWrite: Bool { true }

    private func simulateSearch() {
        guard link != .connected else { return }
        if ProcessInfo.processInfo.arguments.contains("-noStrip") {
            link = .notFound
            return
        }
        link = .searching
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            connectedStripName = "ELK-BLEDOM"
            rssi = -52
            becameReady()
        }
    }

    private func write(_ packet: Data, summary: String) {
        recordPacket(packet, summary: summary)
    }
    #else
    private var canWrite: Bool {
        guard let peripheral, let lightCharacteristic else { return false }
        return !lightCharacteristic.properties.contains(.writeWithoutResponse) || peripheral.canSendWriteWithoutResponse
    }

    private func write(_ packet: Data, summary: String) {
        guard let peripheral, let lightCharacteristic else { return }
        let type: CBCharacteristicWriteType =
            lightCharacteristic.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        peripheral.writeValue(packet, for: lightCharacteristic, type: type)
        recordPacket(packet, summary: summary)
    }
    #endif
}

// The central runs on the main queue, so its callbacks are already on the main actor.
extension StripController: @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        log.notice("bluetooth state \(central.state.rawValue)")
        switch central.state {
        case .poweredOn:
            search()
        case .unauthorized:
            link = .notAllowed
        case .poweredOff, .unsupported:
            lightCharacteristic = nil
            link = .bluetoothOff
        default:
            break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover found: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        guard Self.isStrip(named: advertisedName) || Self.isStrip(named: found.name) else { return }
        let displayName = (advertisedName ?? found.name ?? "ELK-BLEDOM").trimmingCharacters(in: .whitespaces)
        discoveredPeripherals[found.identifier] = found
        let entry = DiscoveredStrip(id: found.identifier, name: displayName, rssi: rssi.intValue)
        if let index = discoveredStrips.firstIndex(where: { $0.id == found.identifier }) {
            discoveredStrips[index] = entry
        } else {
            discoveredStrips.append(entry)
        }
        log.notice("found strip \(displayName, privacy: .public), signal \(rssi.intValue)")
        guard !isScanningAll else { return }
        central.stopScan()
        connect(found)
    }

    func centralManager(_ central: CBCentralManager, didConnect connected: CBPeripheral) {
        guard connected === peripheral else { return }
        log.notice("connected")
        connectedStripName = connected.name?.trimmingCharacters(in: .whitespaces) ?? "ELK-BLEDOM"
        central.stopScan()
        connected.discoverServices([Self.lightingService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect failed: CBPeripheral, error: Error?) {
        log.error("connection failed: \(String(describing: error), privacy: .public)")
        guard failed === peripheral, link != .disconnected else { return }
        link = .notFound
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral lost: CBPeripheral, error: Error?) {
        log.notice("disconnected: \(String(describing: error), privacy: .public)")
        guard lost === peripheral, link != .disconnected, central.state == .poweredOn else { return }
        stopDynamicLoops()
        lightCharacteristic = nil
        rssi = nil
        queue.removeAll()
        search()
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == Self.lightingService }) else {
            log.error("lighting service missing")
            link = .notFound
            return
        }
        peripheral.discoverCharacteristics([Self.writeCharacteristic], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard peripheral === self.peripheral,
              let found = service.characteristics?.first(where: { $0.uuid == Self.writeCharacteristic }) else {
            log.error("light characteristic missing")
            link = .notFound
            return
        }
        lightCharacteristic = found
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: Self.savedStripKey)
        log.notice("ready")
        becameReady()
    }

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard peripheral === self.peripheral, error == nil else { return }
        rssi = RSSI.intValue
    }
}

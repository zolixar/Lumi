import CryptoKit
import Network
import Observation
import Security
import UIKit

enum MacError: Error, CustomLocalizedStringResourceConvertible {
    case notFound, localNetworkNotAllowed, approvalNeeded, refused, needsScreenPermission, stripInUse

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notFound: "Lumi can’t find your Mac. Check that it’s awake, Lumi is open on it, and both are on the same Wi-Fi."
        case .localNetworkNotAllowed: "Lumi can’t reach your Mac. Turn on Local Network for Lumi in the iPhone’s Settings."
        case .approvalNeeded: "Click Allow on your Mac, then try again."
        case .refused: "Your Mac didn’t accept this iPhone. Wait five minutes, then try again and click Allow on the Mac."
        case .needsScreenPermission: "On your Mac, let Lumi record the screen in System Settings, then reopen Lumi there."
        case .stripInUse: "Your Mac is ready, but another app on this iPhone is still using the strip. Close apps such as nRF Connect or duoCo Strip."
        }
    }
}

/// Talks to Lumi on the Mac: movie mode, live couch controls, Wi-Fi light relay, automations, and presets sync.
@MainActor @Observable
final class MacLink {
    static let shared = MacLink()

    /// What this iPhone last knew. The Mac can also start or end movie mode by itself, so `refresh` checks.
    private(set) var isMovieOn = UserDefaults.standard.bool(forKey: "movieModeOn") {
        didSet { UserDefaults.standard.set(isMovieOn, forKey: "movieModeOn") }
    }
    /// The Mac has accepted this iPhone before. Older versions only left the movie mode setting behind.
    private(set) var isPaired = UserDefaults.standard.object(forKey: "macPaired") as? Bool
        ?? (UserDefaults.standard.object(forKey: "movieModeOn") != nil) {
        didSet { UserDefaults.standard.set(isPaired, forKey: "macPaired") }
    }
    private(set) var isReachable = false
    private(set) var isWorking = false
    private(set) var isWaitingForApproval = false

    /// Live telemetry & controls from Mac Movie Mode, for couch-side control on iPhone.
    private(set) var movieSettings = MovieSettingsPayload(
        brightness: 100, intensity: 55, brightnessFloor: 6,
        reaction: .adaptive, ending: .previous, samplingZone: .edges, isAudioReactive: false
    )
    private(set) var liveColour: RGB?
    private(set) var displays: [RemoteDisplay] = []
    private(set) var isScreenDark = false
    private(set) var isAudioReactive = false
    private(set) var remoteSleepTimerEndsAt: Date?
    /// How long that timer runs in all. The Mac doesn't say, so it counts from when this iPhone first heard of it.
    var remoteSleepTimerTotal: TimeInterval = 0

    /// Shown as an alert by the main view.
    var problem: MacError?

    /// The automations the Mac has now.
    private var synced: [Automation]? = UserDefaults.standard.data(forKey: "syncedAutomations")
        .flatMap { try? JSONDecoder().decode([Automation].self, from: $0) } {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(synced), forKey: "syncedAutomations") }
    }
    var hasLatestAutomations: Bool { synced == AutomationStore.shared.automations }

    @ObservationIgnored private let strip = StripController.shared
    /// Cached Bonjour endpoint so repeated calls skip discovery (~50 ms instead of ~2-4 s).
    @ObservationIgnored private var cachedEndpoint: NWEndpoint?
    @ObservationIgnored private var livePollTask: Task<Void, Never>?
    @ObservationIgnored private var outbox = MacOutbox()
    @ObservationIgnored private var courier: Task<Void, Never>?
    /// The latest request. The next one waits for it, so the Mac gets them in the order they were signed.
    @ObservationIgnored private var lastRequest: Task<MovieReply, Error>?
    /// The light as it was before changes that the Mac hasn't confirmed yet.
    @ObservationIgnored private var confirmedLight: LightState?
    /// The light as it will be after them.
    @ObservationIgnored private var expectedLight: LightState?
    /// When a movie setting was last changed here. What the Mac reports just after may be older than that.
    @ObservationIgnored private var settingsEditedAt: ContinuousClock.Instant?

    private static let sendInterval = Duration.milliseconds(90)
    private static let editHold = Duration.seconds(1.5)

    /// Runs a change from a button and shows what went wrong, if anything.
    func attempt(_ change: @escaping () async throws -> Void) {
        Task {
            do { try await change() } catch { problem = error as? MacError }
        }
    }

    // MARK: Movie mode

    /// `patient` keeps trying while the Mac asks its owner to allow this iPhone. Siri can't wait that long.
    func startMovie(patient: Bool) async throws {
        isWorking = true
        defer { isWorking = false }
        let reply: MovieReply
        do {
            reply = try await ask(.on, patient: patient)
        } catch {
            WidgetBridge.publish(problem: "Can’t start on your Mac")
            throw error
        }
        guard reply.status == .on else { throw MacError.refused }

        // Only let go once the Mac has agreed, so a failure leaves the lights as they were.
        applyTelemetry(from: reply)
        isMovieOn = true
        WidgetBridge.publish()
        strip.disconnect()
        startLivePollingIfActive()
        try await Task.sleep(for: .seconds(2))
        if strip.isHeldByAnotherApp { throw MacError.stripInUse }
    }

    /// Ends movie mode and takes the strip back.
    func stopMovie() async throws {
        stopLivePolling()
        isWorking = true
        defer {
            isWorking = false
            isMovieOn = false
            liveColour = nil
            isScreenDark = false
            WidgetBridge.publish()
            strip.start()
        }
        let reply = try await ask(.off)
        applyTelemetry(from: reply)
        adopt(reply)
    }

    /// Light commands need the strip, so they end movie mode first.
    func endMovieIfNeeded() async {
        if isMovieOn { try? await stopMovie() }
    }

    /// Adjusts Mac Movie Mode settings live from the iPhone (couch control!).
    func updateMovieSettings(_ update: MovieSettingsPayload) {
        movieSettings = movieSettings.updated(with: update)
        if let audio = update.isAudioReactive { isAudioReactive = audio }
        settingsEditedAt = .now
        outbox.add(update)
        deliver()
    }

    private func sendSettings(_ update: MovieSettingsPayload) async {
        guard let data = try? JSONEncoder().encode(update),
              let reply = try? await ask(.movieSettings, payload: data) else { return }
        applyTelemetry(from: reply)
    }

    // MARK: Wi-Fi -> BLE Relay

    /// Relays a change made on screen. It shows at once, and a newer one of the same kind takes its place if it is still waiting.
    func relaySoon(_ command: RelayLightCommand) {
        if strip.light != expectedLight { confirmedLight = strip.light }
        let expected = strip.light.after(command)
        expectedLight = expected
        strip.expect(expected)
        outbox.add(command)
        deliver()
    }

    /// Sends what is waiting, one change at a time.
    private func deliver() {
        guard courier == nil else { return }
        courier = Task {
            while let message = outbox.next() {
                let next = ContinuousClock.now + Self.sendInterval
                switch message {
                case .settings(let update): await sendSettings(update)
                case .light(let command): _ = try? await send(command)
                }
                // Done, or given up: from here on the screen shows what the Mac says.
                if outbox.commands.isEmpty { settleLight() }
                try? await Task.sleep(until: next, clock: .continuous)
            }
            courier = nil
        }
    }

    private func settleLight() {
        defer { (confirmedLight, expectedLight) = (nil, nil) }
        // Something else may have changed the light since, such as this iPhone over Bluetooth.
        if let confirmedLight, strip.light == expectedLight { strip.expect(confirmedLight) }
    }

    /// Relays a light command through the Mac when the iPhone is out of direct Bluetooth range.
    @discardableResult
    func relay(_ command: RelayLightCommand, patient: Bool = false, timeout: Duration? = nil) async throws -> MovieReply {
        let reply = try await send(command, patient: patient, timeout: timeout)
        WidgetBridge.publish()
        return reply
    }

    /// Leaves the widgets to `WidgetBridge`, which waits for a drag to settle.
    @discardableResult
    private func send(_ command: RelayLightCommand, patient: Bool = false, timeout: Duration? = nil) async throws -> MovieReply {
        let data = try JSONEncoder().encode(command)
        let reply = try await ask(.lightCommand, payload: data, patient: patient, timeout: timeout)
        applyTelemetry(from: reply)
        // An older answer would pull the slider back from under the finger.
        if outbox.commands.isEmpty {
            settleLight()
            adopt(reply)
        }
        return reply
    }

    /// Takes the Mac's sleep timer off the screen at once. It comes back if the Mac couldn't be told.
    func cancelRemoteSleepTimer() {
        guard let endsAt = remoteSleepTimerEndsAt else { return }
        let total = remoteSleepTimerTotal
        clearRemoteSleepTimer()
        Task {
            guard (try? await relay(.cancelSleepTimer)) == nil, remoteSleepTimerEndsAt == nil else { return }
            remoteSleepTimerEndsAt = endsAt
            remoteSleepTimerTotal = total
            WidgetBridge.publish()
        }
    }

    func clearRemoteSleepTimer() {
        remoteSleepTimerEndsAt = nil
        remoteSleepTimerTotal = 0
    }

    // MARK: Live Polling (while Movie Mode is active & app in foreground)

    func startLivePollingIfActive() {
        guard isMovieOn, UIApplication.shared.applicationState == .active else { return }
        guard livePollTask == nil else { return }
        livePollTask = Task { [weak self] in
            while !Task.isCancelled, let self, self.isMovieOn {
                if let reply = try? await self.ask(.status) {
                    self.applyTelemetry(from: reply)
                    if reply.status == .off {
                        self.isMovieOn = false
                        self.liveColour = nil
                        self.isScreenDark = false
                        self.adopt(reply)
                        self.strip.start()
                        WidgetBridge.publish()
                        break
                    }
                }
                try? await Task.sleep(for: .milliseconds(1200))
            }
            self?.livePollTask = nil
        }
    }

    func stopLivePolling() {
        livePollTask?.cancel()
        livePollTask = nil
    }

    // MARK: Keeping up & Sync

    /// Catches up with what the Mac did while Lumi was closed.
    func refresh() async {
        guard isPaired, !isWorking else { return }
        let reply = try? await ask(.status)
        guard !isWorking else { return }
        if let reply {
            applyTelemetry(from: reply)
        }
        if reply?.status == .on {
            isMovieOn = true
            strip.disconnect()
            startLivePollingIfActive()
            return
        }
        if let reply { adopt(reply) }
        if isMovieOn {
            isMovieOn = false
            liveColour = nil
            isScreenDark = false
            strip.start()
        }
        if reply != nil {
            if !hasLatestAutomations { await syncQuietly() }
            await syncPresetsQuietly()
            await syncConfigQuietly()
        }
    }

    func syncAutomations(patient: Bool) async throws {
        isWorking = true
        defer { isWorking = false }
        try await sendAutomations(patient: patient)
        await syncPresetsQuietly()
        await syncConfigQuietly()
    }

    /// For changes made while the Mac may be asleep. `refresh` tries again later.
    func syncQuietly() async {
        try? await sendAutomations(patient: false)
    }

    func syncPresetsQuietly() async {
        guard isPaired else { return }
        guard let data = try? JSONEncoder().encode(PresetStore.shared.presets) else { return }
        _ = try? await ask(.presets, payload: data, patient: false)
    }

    func syncConfigQuietly() async {
        guard isPaired else { return }
        let config = SyncConfigPayload(
            solarLocation: SolarLocation.load(),
            calibration: strip.calibration,
            swapGreenBlue: strip.swapGreenBlue,
            circadianEnabled: Lights.isCircadianEnabled,
            showFollowSun: Lights.isFollowSunFeatureEnabled,
            quickColours: QuickColourStore.shared.colours
        )
        guard let data = try? JSONEncoder().encode(config) else { return }
        _ = try? await ask(.syncConfig, payload: data, patient: false)
    }

    func syncAllQuietly() async {
        guard isPaired else { return }
        await syncQuietly()
        await syncPresetsQuietly()
        await syncConfigQuietly()
    }

    private func sendAutomations(patient: Bool) async throws {
        let list = AutomationStore.shared.automations
        let reply = try await ask(.automations, payload: JSONEncoder().encode(list), patient: patient)
        applyTelemetry(from: reply)
        synced = list
    }

    private func applyTelemetry(from reply: MovieReply) {
        if !isEditingSettings {
            if let settings = reply.movieSettings { movieSettings = settings }
            if let audio = reply.isAudioReactive { isAudioReactive = audio }
        }
        if let live = reply.liveColour { liveColour = live }
        if let list = reply.displays { displays = list }
        if let dark = reply.isScreenDark { isScreenDark = dark }
        if let end = reply.sleepTimerEndsAt, abs(end.timeIntervalSince(remoteSleepTimerEndsAt ?? .distantPast)) > 5 {
            remoteSleepTimerTotal = max(end.timeIntervalSinceNow, 0)
        }
        remoteSleepTimerEndsAt = reply.sleepTimerEndsAt
    }

    private var isEditingSettings: Bool {
        outbox.settings != nil || settingsEditedAt.map { .now - $0 < Self.editHold } ?? false
    }

    private func adopt(_ reply: MovieReply) {
        guard outbox.commands.isEmpty else { return }
        if let light = reply.light, let date = reply.changedAt { strip.adopt(light, changedAt: date) }
    }

    // MARK: Asking

    private func ask(_ action: MovieRequest.Action, payload: Data? = nil, patient: Bool = false, timeout: Duration? = nil) async throws -> MovieReply {
        defer { isWaitingForApproval = false }
        let deadline = ContinuousClock.now + .seconds(45)
        while true {
            let reply = try await askInTurn(action, payload: payload, timeout: timeout)
            switch reply.status {
            case .on, .off:
                isPaired = true
                return reply
            case .needsScreenPermission:
                isPaired = true
                throw MacError.needsScreenPermission
            case .refused:
                isPaired = false
                throw MacError.refused
            case .waitingForApproval:
                guard patient, ContinuousClock.now < deadline else { throw MacError.approvalNeeded }
                isWaitingForApproval = true
                try await Task.sleep(for: .seconds(1.5))
            }
        }
    }

    private func askInTurn(_ action: MovieRequest.Action, payload: Data?, timeout: Duration?) async throws -> MovieReply {
        let previous = lastRequest
        let request = Task {
            _ = await previous?.result
            return try await askOnce(action, payload: payload, timeout: timeout)
        }
        lastRequest = request
        return try await request.value
    }

    /// `timeout` is for changes that make the Mac connect to the strip first.
    private func askOnce(_ action: MovieRequest.Action, payload: Data?, timeout: Duration?) async throws -> MovieReply {
        // Fast path: try the cached Bonjour endpoint first before re-browsing the LAN.
        if let cached = cachedEndpoint {
            if let request = try? MovieRequest(action, payload: payload, deviceName: UIDevice.current.name, key: Self.signingKey()),
               let reply = try? await MovieRemote.send(request, to: cached, timeout: timeout ?? .seconds(2.5)) {
                isReachable = true
                return reply
            }
            cachedEndpoint = nil
        }

        do {
            let mac = try await MovieRemote.findMac()
            let request = try MovieRequest(action, payload: payload, deviceName: UIDevice.current.name, key: Self.signingKey())
            let reply = try await MovieRemote.send(request, to: mac, timeout: timeout ?? .seconds(10))
            cachedEndpoint = mac
            isReachable = true
            return reply
        } catch MovieRemoteError.localNetworkNotAllowed {
            isReachable = false
            throw MacError.localNetworkNotAllowed
        } catch {
            isReachable = false
            throw MacError.notFound
        }
    }

    /// This iPhone's identity to the Mac. Readable while locked, so Siri works from the Lock Screen.
    private static func signingKey() throws -> Curve25519.Signing.PrivateKey {
        let query: [CFString: Any] = [kSecClass: kSecClassGenericPassword,
                                      kSecAttrService: "\(LumiConfiguration.bundleID).movie", kSecAttrAccount: "signing-key"]
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query.merging([kSecReturnData: true]) { $1 } as CFDictionary, &found)
        if status == errSecSuccess, let data = found as? Data {
            return try Curve25519.Signing.PrivateKey(rawRepresentation: data)
        }
        guard status == errSecItemNotFound else { throw MacError.refused }
        let key = Curve25519.Signing.PrivateKey()
        let item = query.merging([kSecValueData: key.rawRepresentation,
                                  kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { $1 }
        guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw MacError.refused }
        return key
    }
}

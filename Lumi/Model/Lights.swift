import SwiftUI

/// The one way screens, widgets, and Siri change the lights.
/// Automatically hands back the strip from Movie Mode, and seamlessly relays over Wi-Fi through the Mac
/// whenever the iPhone is out of direct Bluetooth range.
@MainActor
enum Lights {
    private static var strip: StripController { .shared }
    private static var mac: MacLink { .shared }

    /// True when Bluetooth isn't connected locally, but a paired Mac is reachable on Wi-Fi to relay commands.
    static var isRelayingViaMac: Bool {
        strip.link != .connected && !mac.isMovieOn && mac.isPaired && mac.isReachable
    }

    static var canChange: Bool {
        strip.link == .connected || mac.isMovieOn || isRelayingViaMac
    }

    static var activeSleepTimerEndsAt: Date? {
        if let local = strip.sleepTimerEndsAt, local > .now { return local }
        if let remote = mac.remoteSleepTimerEndsAt, remote > .now { return remote }
        return nil
    }

    /// How much of the sleep timer is left, 1...0.
    static func sleepTimerFraction(at date: Date = .now) -> Double {
        guard let endsAt = activeSleepTimerEndsAt else { return 0 }
        let total = endsAt == strip.sleepTimerEndsAt ? strip.sleepTimerTotal : mac.remoteSleepTimerTotal
        guard total > 0 else { return 1 }
        return min(max(endsAt.timeIntervalSince(date) / total, 0), 1)
    }

    /// Every full second before `end`, so all countdowns on a screen change together.
    nonisolated static func ticks(to end: Date) -> PeriodicTimelineSchedule { .init(from: end - 86400, by: 1) }

    nonisolated static func countdown(to end: Date, from date: Date = .now) -> String {
        let left = Duration.seconds(max(0, end.timeIntervalSince(date).rounded()))
        return left.formatted(.time(pattern: left >= .seconds(3600) ? .hourMinuteSecond : .minuteSecond))
    }

    // MARK: Follow the Sun (Circadian)

    static let showFollowSunKey = "showFollowSun"
    /// Read by the switches too, so they follow a change made by Siri, in Settings or from the Mac.
    static let circadianKey = "circadianEnabled"

    static var isFollowSunFeatureEnabled: Bool {
        get { (UserDefaults.standard.object(forKey: showFollowSunKey) as? Bool) ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: showFollowSunKey)
            if !newValue {
                UserDefaults.standard.set(false, forKey: circadianKey)
            }
            Task { await mac.syncConfigQuietly() }
        }
    }

    static var isCircadianEnabled: Bool {
        get { isFollowSunFeatureEnabled && UserDefaults.standard.bool(forKey: circadianKey) }
        set {
            let active = isFollowSunFeatureEnabled && newValue
            UserDefaults.standard.set(active, forKey: circadianKey)
            if active {
                let look = CircadianLighting.reading().look
                apply(look)
            }
            Task { await mac.syncConfigQuietly() }
        }
    }

    // MARK: Interactive Changes

    static func change(_ change: @escaping (StripController) -> Void) {
        if mac.isMovieOn {
            Task { try? await changeForSiri(change) }
            return
        }
        change(strip)
    }

    static func setPower(_ on: Bool) {
        if isRelayingViaMac {
            Task { _ = try? await mac.relay(.power(on)) }
            return
        }
        change { $0.setPower(on) }
    }

    static func setColour(_ rgb: RGB, animated: Bool = true) {
        if isRelayingViaMac {
            Task { _ = try? await mac.relay(.colour(rgb)) }
            return
        }
        change { $0.setColour(rgb, animated: animated) }
    }

    static func setBrightness(_ percent: Int) {
        if isRelayingViaMac {
            Task { _ = try? await mac.relay(.brightness(percent)) }
            return
        }
        change { $0.setBrightness(percent) }
    }

    static func setEffect(_ effect: StripEffect) {
        if isRelayingViaMac {
            Task { _ = try? await mac.relay(.effect(effect.code)) }
            return
        }
        change { $0.setEffect(effect) }
    }

    static func setEffectSpeed(_ speed: Int) {
        if isRelayingViaMac {
            Task { _ = try? await mac.relay(.effectSpeed(speed)) }
            return
        }
        change { $0.setEffectSpeed(speed) }
    }

    static func setScene(_ scene: AmbientScene) {
        if isRelayingViaMac {
            Task { _ = try? await mac.relay(.scene(scene)) }
            return
        }
        change { $0.setScene(scene) }
    }

    static func apply(_ look: Look) {
        if isRelayingViaMac {
            Task { _ = try? await mac.relay(.look(look)) }
            return
        }
        change { $0.apply(look) }
    }

    static func startSleepTimer(minutes: Int) {
        if isRelayingViaMac {
            Task { _ = try? await mac.relay(.sleepTimer(minutes: minutes)) }
            return
        }
        change { $0.startSleepTimer(minutes: minutes) }
        WidgetBridge.publish()
        // The timer already runs here. The Mac takes it over if it can, so the iPhone is free to sleep.
        Task { await handOffSleepTimer() }
    }

    /// Shorter timers aren't worth moving: the strip would change hands just before the fade.
    nonisolated static let shortestHandOff = 5

    /// Whole minutes to ask the Mac for, or nil if the timer should stay on this iPhone.
    nonisolated static func minutesToHandOff(endsAt: Date?, isMacReady: Bool, now: Date = .now) -> Int? {
        guard isMacReady, let endsAt else { return nil }
        let minutes = Int((endsAt.timeIntervalSince(now) / 60).rounded(.up))
        return minutes >= shortestHandOff ? minutes : nil
    }

    /// Moves a long sleep timer to the Mac. The strip accepts one connection, so this iPhone lets go of it first,
    /// and takes it back, with its own timer still running, if the Mac doesn't manage.
    @discardableResult
    private static func handOffSleepTimer() async -> Bool {
        let endsAt = strip.sleepTimerEndsAt
        let isMacReady = mac.isPaired && mac.isReachable && !mac.isMovieOn && strip.link == .connected
        guard let minutes = minutesToHandOff(endsAt: endsAt, isMacReady: isMacReady) else { return false }
        let look = strip.light.look, total = strip.sleepTimerTotal
        strip.pause()
        // The light first: the Mac may not know what is on, and the timer fades from there.
        do {
            try await mac.relay(.look(look), timeout: .seconds(15))
            try await mac.relay(.sleepTimer(minutes: minutes), timeout: .seconds(15))
            guard mac.remoteSleepTimerEndsAt != nil else { throw MacError.notFound }
        } catch {
            strip.start()
            return false
        }
        let wasCancelled = strip.sleepTimerEndsAt != endsAt
        strip.cancelSleepTimer()
        if wasCancelled {
            _ = try? await mac.relay(.cancelSleepTimer)
        } else {
            mac.remoteSleepTimerTotal = total
        }
        WidgetBridge.publish()
        return true
    }

    static func cancelSleepTimer() {
        strip.cancelSleepTimer()
        if mac.remoteSleepTimerEndsAt != nil {
            Task { _ = try? await mac.relay(.cancelSleepTimer) }
        }
        WidgetBridge.publish()
    }

    static func startSleepTimerForIntent(minutes: Int) async throws {
        // While this iPhone has the strip, the Mac can't reach it.
        if mac.isPaired, strip.link != .connected,
           (try? await mac.relay(.sleepTimer(minutes: minutes))) != nil, mac.remoteSleepTimerEndsAt != nil {
            return
        }
        try await changeForSiri { $0.startSleepTimer(minutes: minutes) }
    }

    // MARK: Siri & Widget Background Execution

    private static var changesUnderway = 0

    static func changeForSiri(_ change: (StripController) -> Void, relayFallback: RelayLightCommand? = nil) async throws {
        release?.cancel()
        changesUnderway += 1
        defer {
            changesUnderway -= 1
            letGoIfInBackground()
        }
        await mac.endMovieIfNeeded()
        do {
            try await strip.perform(change)
        } catch {
            // Automatic Wi-Fi relay fallback when iPhone is out of Bluetooth range!
            if let relayFallback, mac.isPaired, (try? await mac.relay(relayFallback)) != nil {
                return
            }
            WidgetBridge.publish(problem: "Can’t reach the strip")
            throw error
        }
        WidgetBridge.publish()
    }

    /// Don't keep the strip from the Mac when no one is looking at the app. The short wait lets several
    /// taps on a widget share one connection, instead of one tap cutting off the next.
    static func letGoIfInBackground() {
        guard UIApplication.shared.applicationState == .background, changesUnderway == 0 else { return }
        if needsStripInBackground { keepStrip() } else { letGo(after: .seconds(3)) }
    }

    /// A sleep timer or a Living Light scene is made here, moment by moment, so it ends once the strip is let go.
    nonisolated static func needsStrip(sleepTimerEndsAt: Date?, light: LightState) -> Bool {
        sleepTimerEndsAt != nil || (light.isOn && light.mode == .scene)
    }

    private static var needsStripInBackground: Bool {
        !mac.isMovieOn && strip.link == .connected && needsStrip(sleepTimerEndsAt: strip.sleepTimerEndsAt, light: strip.light)
    }

    // MARK: App in and out of view

    private static var release: Task<Void, Never>?
    private static var backgroundTask = UIBackgroundTaskIdentifier.invalid

    static func appBecameActive() {
        release?.cancel()
        endBackgroundTask()
        // Reconnect, unless the user chose to disconnect or the Mac has the strip.
        if !mac.isMovieOn, strip.link != .disconnected || strip.isPaused { strip.start() }
        AutomationStore.shared.startRunning()
        WidgetBridge.publish()
        Task {
            await mac.refresh()
            if mac.isMovieOn { mac.startLivePollingIfActive() }
        }
    }

    /// Lets go of the strip soon after leaving, so automations on the Mac can reach it. Not while a sleep timer or scene needs it.
    static func appEnteredBackground() {
        mac.stopLivePolling()
        if needsStripInBackground { keepStrip() } else { letGo(after: .seconds(8)) }
    }

    /// Holds on to the strip until the timer has ended or the scene is off, then lets go of it.
    /// Automations keep running here meanwhile, since the Mac can't reach the strip.
    private static func keepStrip() {
        release?.cancel()
        beginBackgroundTask()
        release = Task {
            if await handOffSleepTimer() {
                AutomationStore.shared.stopRunning()
                endBackgroundTask()
                return
            }
            while !Task.isCancelled, needsStripInBackground {
                // iOS lets an app with a Bluetooth connection run for a moment whenever the strip answers. Asking for the
                // signal strength brings such an answer and sends the controller nothing.
                strip.readRSSI()
                try? await Task.sleep(for: .seconds(4))
            }
            guard !Task.isCancelled else { return }
            letGo(after: .seconds(3))
        }
    }

    private static func beginBackgroundTask() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask { endBackgroundTask() }
    }

    private static func letGo(after delay: Duration) {
        AutomationStore.shared.stopRunning()
        release?.cancel()
        beginBackgroundTask()
        release = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            strip.pause()
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            endBackgroundTask()
        }
    }

    private static func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}

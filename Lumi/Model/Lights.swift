import UIKit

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

    // MARK: Follow the Sun (Circadian)

    static let showFollowSunKey = "showFollowSun"

    static var isFollowSunFeatureEnabled: Bool {
        get { (UserDefaults.standard.object(forKey: showFollowSunKey) as? Bool) ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: showFollowSunKey)
            if !newValue {
                UserDefaults.standard.set(false, forKey: "circadianEnabled")
            }
            Task { await mac.syncConfigQuietly() }
        }
    }

    static var isCircadianEnabled: Bool {
        get { isFollowSunFeatureEnabled && UserDefaults.standard.bool(forKey: "circadianEnabled") }
        set {
            let active = isFollowSunFeatureEnabled && newValue
            UserDefaults.standard.set(active, forKey: "circadianEnabled")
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
        // If Mac is paired and reachable, offloading long timers to Mac lets the iPhone sleep freely.
        if mac.isPaired && mac.isReachable && minutes >= 5 && strip.link != .connected {
            Task { _ = try? await mac.relay(.sleepTimer(minutes: minutes)) }
            return
        }
        change { $0.startSleepTimer(minutes: minutes) }
        WidgetBridge.publish()
    }

    static func cancelSleepTimer() {
        strip.cancelSleepTimer()
        if mac.remoteSleepTimerEndsAt != nil {
            Task { _ = try? await mac.relay(.cancelSleepTimer) }
        }
        WidgetBridge.publish()
    }

    static func startSleepTimerForIntent(minutes: Int) async throws {
        if mac.isPaired {
            if (try? await mac.relay(.sleepTimer(minutes: minutes))) != nil {
                return
            }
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
        // Don't drop connection immediately if a local sleep timer or scene is actively running.
        guard strip.sleepTimerEndsAt == nil else { return }
        letGo(after: .seconds(3))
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

    /// Lets go of the strip soon after leaving, so automations on the Mac can reach it.
    static func appEnteredBackground() {
        mac.stopLivePolling()
        AutomationStore.shared.stopRunning()
        letGo(after: .seconds(8))
    }

    private static func letGo(after delay: Duration) {
        release?.cancel()
        if backgroundTask == .invalid {
            backgroundTask = UIApplication.shared.beginBackgroundTask { endBackgroundTask() }
        }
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

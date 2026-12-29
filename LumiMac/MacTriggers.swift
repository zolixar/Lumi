import AppKit
import CoreMediaIO
import Observation
import os

/// Smart desk-aware macOS triggers:
/// - Follow Mac sleep/wake & screen lock
/// - Auto Movie Mode when known video players enter fullscreen
/// - Automatic warm fill light when the Mac's webcam is active during video calls
/// - Follow the Sun (circadian lighting)
@MainActor @Observable
final class MacTriggers {
    static let shared = MacTriggers()

    var followMacSleep: Bool {
        didSet { UserDefaults.standard.set(followMacSleep, forKey: "trigger.followMacSleep") }
    }
    var autoMovieForVideoApps: Bool {
        didSet {
            UserDefaults.standard.set(autoMovieForVideoApps, forKey: "trigger.autoMovie")
            updatePolling()
        }
    }
    var cameraFillLight: Bool {
        didSet {
            UserDefaults.standard.set(cameraFillLight, forKey: "trigger.cameraFill")
            updatePolling()
        }
    }
    var showFollowSun: Bool {
        didSet {
            UserDefaults.standard.set(showFollowSun, forKey: "trigger.showFollowSun")
            if !showFollowSun && circadianEnabled {
                circadianEnabled = false
            }
        }
    }
    var circadianEnabled: Bool {
        didSet {
            UserDefaults.standard.set(circadianEnabled, forKey: "trigger.circadian")
            updatePolling()
            if circadianEnabled { Task { await applyCircadianIfAppropriate() } }
        }
    }
    var hotkeysEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hotkeysEnabled, forKey: "trigger.hotkeys")
            applyHotkeys()
        }
    }

    private(set) var isCameraActive = false
    private(set) var autoStartedMovie = false

    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var savedBeforeSleep: Look?
    @ObservationIgnored private var wasOnBeforeSleep = false
    @ObservationIgnored private var savedBeforeCamera: LightState?
    @ObservationIgnored private var lastCircadianTick = Date.distantPast
    @ObservationIgnored private let log = Logger(subsystem: LumiConfiguration.bundleID, category: "triggers")

    private static let videoAppBundleIDs: Set<String> = [
        "com.colliderli.iina",
        "org.videolan.vlc",
        "com.firecore.infuse",
        "com.apple.QuickTimePlayerX",
        "com.apple.TV",
        "com.movist.MovistPro",
        "com.eltima.elmedia6",
        "tv.plex.desktop",
    ]

    private init() {
        let d = UserDefaults.standard
        followMacSleep = d.bool(forKey: "trigger.followMacSleep")
        autoMovieForVideoApps = d.bool(forKey: "trigger.autoMovie")
        cameraFillLight = d.bool(forKey: "trigger.cameraFill")
        let showSun = d.object(forKey: "trigger.showFollowSun") as? Bool ?? true
        showFollowSun = showSun
        circadianEnabled = showSun && d.bool(forKey: "trigger.circadian")
        hotkeysEnabled = d.object(forKey: "trigger.hotkeys") as? Bool ?? true
    }

    func start() {
        observeSleepAndLock()
        applyHotkeys()
        updatePolling()
    }

    private func applyHotkeys() {
        if hotkeysEnabled {
            GlobalHotkeys.shared.register(
                onToggleLights: { Task { await MovieMode.shared.toggleLights() } },
                onToggleMovie: {
                    if MovieMode.shared.isOn {
                        Task { await MovieMode.shared.stop() }
                    } else {
                        MovieMode.shared.start()
                    }
                }
            )
        } else {
            GlobalHotkeys.shared.unregister()
        }
    }

    // MARK: Sleep / Wake / Lock

    private func observeSleepAndLock() {
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in await MacTriggers.shared.handleSleep() }
        }
        ws.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in await MacTriggers.shared.handleWake() }
        }
        let dist = DistributedNotificationCenter.default()
        dist.addObserver(forName: NSNotification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { _ in
            Task { @MainActor in await MacTriggers.shared.handleSleep() }
        }
        dist.addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
            Task { @MainActor in await MacTriggers.shared.handleWake() }
        }
    }

    private func handleSleep() async {
        let movie = MovieMode.shared
        if movie.isOn {
            await movie.stop()
        }
        guard followMacSleep else { return }
        if movie.strip.light.isOn {
            wasOnBeforeSleep = true
            savedBeforeSleep = movie.strip.light.look
            await movie.performOneShot { $0.setPower(false) }
            log.notice("turned lights off for Mac sleep")
        }
    }

    private func handleWake() async {
        guard followMacSleep, wasOnBeforeSleep else { return }
        wasOnBeforeSleep = false
        let movie = MovieMode.shared
        guard !movie.isOn else { return }
        if circadianEnabled {
            let look = CircadianLighting.reading().look
            await movie.performOneShot { $0.apply(look) }
        } else if let look = savedBeforeSleep {
            await movie.performOneShot { $0.apply(look) }
        }
        log.notice("restored lights on Mac wake")
    }

    // MARK: Periodic Smart Checks

    private func updatePolling() {
        let needed = autoMovieForVideoApps || cameraFillLight || circadianEnabled
        if !needed {
            pollTask?.cancel()
            pollTask = nil
            return
        }
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(for: .seconds(2.5))
            }
        }
    }

    private func tick() async {
        if cameraFillLight {
            await checkCamera()
        }
        if autoMovieForVideoApps {
            await checkFullscreenVideo()
        }
        if circadianEnabled, Date.now.timeIntervalSince(lastCircadianTick) >= 300 {
            lastCircadianTick = .now
            await applyCircadianIfAppropriate()
        }
    }

    private func checkCamera() async {
        let active = Self.isAnyCameraInUse()
        guard active != isCameraActive else { return }
        isCameraActive = active
        let movie = MovieMode.shared
        if active {
            guard !movie.isOn else { return }
            savedBeforeCamera = movie.strip.light
            let fill = Look.colour(RGB(kelvin: 4400), brightness: 85)
            await movie.performOneShot { $0.apply(fill) }
            log.notice("camera active -> enabled meeting fill light")
        } else if let previous = savedBeforeCamera {
            savedBeforeCamera = nil
            guard !movie.isOn else { return }
            await movie.performOneShot {
                if previous.isOn { $0.apply(previous.look) } else { $0.setPower(false) }
            }
            log.notice("camera stopped -> restored previous light")
        }
    }

    private func checkFullscreenVideo() async {
        let movie = MovieMode.shared
        let playingFullscreen = Self.isKnownVideoPlayerFullscreen()
        if playingFullscreen, !movie.isOn, !movie.needsPermission {
            autoStartedMovie = true
            movie.start()
            log.notice("auto-started Movie Mode for fullscreen video player")
        } else if !playingFullscreen, autoStartedMovie, movie.isOn {
            autoStartedMovie = false
            await movie.stop()
            log.notice("auto-stopped Movie Mode after fullscreen video ended")
        }
    }

    private func applyCircadianIfAppropriate() async {
        let movie = MovieMode.shared
        guard circadianEnabled, !movie.isOn, !isCameraActive, movie.strip.light.isOn else { return }
        let look = CircadianLighting.reading().look
        await movie.performOneShot { $0.apply(look) }
    }

    /// Queries CoreMediaIO to detect if any camera is currently streaming (no camera permission needed).
    private static func isAnyCameraInUse() -> Bool {
        var address = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
        var size: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(CMIOObjectID(kCMIOObjectSystemObject), &address, 0, nil, &size) == noErr,
              size > 0 else { return false }
        let count = Int(size) / MemoryLayout<CMIOObjectID>.size
        var devices = [CMIOObjectID](repeating: 0, count: count)
        var used: UInt32 = 0
        guard CMIOObjectGetPropertyData(CMIOObjectID(kCMIOObjectSystemObject), &address, 0, nil, size, &used, &devices) == noErr else {
            return false
        }
        var runningAddress = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
        for device in devices {
            var isRunning: UInt32 = 0
            let propSize = UInt32(MemoryLayout<UInt32>.size)
            var propUsed: UInt32 = 0
            if CMIOObjectGetPropertyData(device, &runningAddress, 0, nil, propSize, &propUsed, &isRunning) == noErr, isRunning != 0 {
                return true
            }
        }
        return false
    }

    /// Checks whether the frontmost app is a known video player with a window filling an entire screen.
    private static func isKnownVideoPlayerFullscreen() -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication,
              let bundleID = front.bundleIdentifier,
              videoAppBundleIDs.contains(bundleID) else { return false }
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        let pid = front.processIdentifier
        let screenFrames = NSScreen.screens.map(\.frame)
        for info in list {
            guard (info[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict) else { continue }
            for screen in screenFrames {
                if abs(bounds.width - screen.width) <= 4 && abs(bounds.height - screen.height) <= 4 {
                    return true
                }
            }
        }
        return false
    }
}

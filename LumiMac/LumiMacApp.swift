import Observation
import SwiftUI

@main
struct LumiMacApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    // The menu bar item is AppKit's, because SwiftUI's can't tell a right-click from a left one.
    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let movie = MovieMode.shared
    private let pin = PanelPin()
    private var item: NSStatusItem?
    private lazy var popover: NSPopover = {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.delegate = self
        let content = NSHostingController(rootView: MoviePanel(movie: movie, pin: pin, quit: { [weak self] in self?.quit() }))
        content.sizingOptions = .preferredContentSize
        popover.contentViewController = content
        return popover
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Unit tests run inside the app, and must not answer a real iPhone.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        movie.listenForPhones()
        MacTriggers.shared.start()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        self.item = item
        updateIcon()
        followPin()
    }

    /// A pinned panel stays when another app is clicked. The menu bar icon still closes it.
    private func followPin() {
        withObservationTracking {
            popover.behavior = pin.isOn ? .applicationDefined : .transient
        } onChange: { [weak self] in
            Task { @MainActor in self?.followPin() }
        }
    }

    private func updateIcon() {
        withObservationTracking {
            let symbol = movie.isOn
                ? (movie.isAudioReactive ? "waveform" : "light.strip.2.fill")
                : (movie.strip.light.isOn ? "light.strip.2.fill" : "light.strip.2")
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Lumi")
            // The menu bar colours it to suit the wallpaper.
            image?.isTemplate = true
            item?.button?.image = image
            item?.button?.toolTip = movie.isOn ? "Lumi: movie mode is on" : (movie.strip.light.isOn ? "Lumi: lights on" : "Lumi")
        } onChange: { [weak self] in
            Task { @MainActor in self?.updateIcon() }
        }
    }

    // MARK: Popover Lifecycle

    func popoverWillShow(_ notification: Notification) {
        movie.setPopoverOpen(true)
    }

    func popoverDidClose(_ notification: Notification) {
        movie.setPopoverOpen(false)
    }

    // MARK: Clicks

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            popover.performClose(nil)
            showMenu()
        } else if popover.isShown {
            popover.performClose(nil)
        } else if let button = item?.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func showMenu() {
        // Attached only while open, or a left click would show it too.
        item?.menu = makeMenu()
        item?.button?.performClick(nil)
        item?.menu = nil
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        add(movie.isOn ? "Turn Off Movie Mode" : "Turn On Movie Mode", #selector(toggleMovie), to: menu)
        add(movie.strip.light.isOn ? "Turn Lights Off" : "Turn Lights On", #selector(toggleLights), to: menu)
        menu.addItem(.separator())

        if !movie.presets.isEmpty {
            let modesMenu = NSMenu()
            for (index, preset) in movie.presets.prefix(10).enumerated() {
                let entry = add(preset.name, #selector(choosePreset), to: modesMenu)
                entry.tag = index
            }
            let parent = NSMenuItem(title: "Modes", action: nil, keyEquivalent: "")
            parent.submenu = modesMenu
            menu.addItem(parent)
        }

        if movie.displays.count > 1 {
            let displays = NSMenu()
            for display in movie.displays {
                let entry = add(display.name, #selector(chooseDisplay), to: displays)
                entry.tag = Int(display.id)
                entry.state = display.id == movie.displayID ? .on : .off
            }
            let parent = NSMenuItem(title: "Display", action: nil, keyEquivalent: "")
            parent.submenu = displays
            menu.addItem(parent)
        }
        add("Open at Login", #selector(toggleLogin), to: menu).state = movie.opensAtLogin ? .on : .off
        menu.addItem(.separator())
        add("Quit Lumi", #selector(quit), key: "q", to: menu)
        return menu
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, key: String = "", to menu: NSMenu) -> NSMenuItem {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        entry.target = self
        return entry
    }

    @objc private func toggleMovie() {
        if movie.isOn {
            Task { await movie.stop() }
        } else {
            movie.start()
            // The panel explains what to allow.
            if movie.needsPermission { DispatchQueue.main.async { self.clicked() } }
        }
    }

    @objc private func toggleLights() {
        Task { await movie.toggleLights() }
    }

    @objc private func choosePreset(_ sender: NSMenuItem) {
        let presets = movie.presets
        guard sender.tag >= 0, sender.tag < presets.count else { return }
        let look = presets[sender.tag].look
        movie.applyFromMac { $0.apply(look) }
    }

    @objc private func chooseDisplay(_ sender: NSMenuItem) { movie.follow(CGDirectDisplayID(sender.tag)) }
    @objc private func toggleLogin() { movie.setOpensAtLogin(!movie.opensAtLogin) }
    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: Quitting

    /// Leaves the strip on its ending colour and frees it first. That must finish before quitting begins:
    /// `.terminateLater` would block the main queue that the cleanup itself needs.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard movie.isRunning else { return .terminateNow }
        // Don't hold up a log out or shut down.
        if NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: kAEQuitReason) != nil {
            return .terminateNow
        }
        Task {
            await movie.stop()
            sender.terminate(nil)
        }
        return .terminateCancel
    }
}

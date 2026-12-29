import SwiftUI

struct RootView: View {
    enum Screen: Hashable { case home, modes, effects, automations, settings }

    @State private var screen = Screen.home
    @State private var mac = MacLink.shared
    @AppStorage("appearanceMode") private var appearanceMode: AppearanceMode = .system
    private let forcedScheme: ColorScheme?

    init() {
        var schemeOverride: ColorScheme?
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-screen"), idx + 1 < args.count {
            switch args[idx + 1] {
            case "modes": _screen = State(initialValue: .modes)
            case "effects": _screen = State(initialValue: .effects)
            case "automations": _screen = State(initialValue: .automations)
            case "settings": _screen = State(initialValue: .settings)
            default: break
            }
        }
        if let idx = args.firstIndex(of: "-appearance"), idx + 1 < args.count {
            switch args[idx + 1].lowercased() {
            case "light": schemeOverride = .light
            case "dark": schemeOverride = .dark
            default: break
            }
        }
        #endif
        self.forcedScheme = schemeOverride
    }

    private var effectiveColorScheme: ColorScheme? {
        forcedScheme ?? appearanceMode.colorScheme
    }

    var body: some View {
        TabView(selection: $screen) {
            Tab("Home", systemImage: "house.fill", value: .home) { HomeScreen(screen: $screen) }
            Tab("Modes", systemImage: "square.grid.2x2.fill", value: .modes) { ModesScreen() }
            Tab("Effects", systemImage: "sparkles", value: .effects) { EffectsScreen() }
            Tab("Automations", systemImage: "clock.fill", value: .automations) { AutomationsScreen() }
            Tab("Settings", systemImage: "gearshape.fill", value: .settings) { SettingsScreen() }
        }
        // From widgets and Shortcuts. iOS hands widget links straight to the app, so they need no registered scheme.
        .onOpenURL { url in
            switch url.host() {
            case "home": screen = .home
            case "modes": screen = .modes
            case "effects": screen = .effects
            case "automations": screen = .automations
            case "settings": screen = .settings
            default: break
            }
        }
        .tint(DS.Colors.green)
        .preferredColorScheme(effectiveColorScheme)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .alert("Your Mac", isPresented: Binding(get: { mac.problem != nil }, set: { if !$0 { mac.problem = nil } }),
               presenting: mac.problem) { _ in
            Button("OK") {}
        } message: { Text($0.localizedStringResource) }
    }
}

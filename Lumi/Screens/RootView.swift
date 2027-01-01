import SwiftUI

struct RootView: View {
    @State private var router = Router()
    @AppStorage("appearanceMode") private var appearanceMode = AppearanceMode.standard
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let forcedScheme: ColorScheme?
    /// The link Lumi was opened with. A sheet asked for before the first screen is there never appears, so it waits until then.
    @State private var launchLink: URL?
    @State private var isReady = false

    init() {
        var schemeOverride: ColorScheme?
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-screen"), idx + 1 < args.count, let url = URL(string: "lumi://\(args[idx + 1])") {
            _launchLink = State(initialValue: url)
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

    var body: some View {
        // The tab view keeps each screen as it was left. Its own bar is replaced by the dock, which has room for the round button.
        TabView(selection: $router.screen) {
            ForEach(Router.Screen.allCases) { screen in
                Tab(value: screen) {
                    content(of: screen)
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
            }
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: TabDock.spacing) {
                if let toast = router.toast {
                    ToastView(toast: toast)
                        .padding(.bottom, router.screen == .effects ? router.effectsBarHeight + TabDock.spacing : 0)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 8)))
                }
                TabDock()
            }
            .animation(reduceMotion ? DS.Motion.fade : DS.Motion.slide, value: router.toast?.id)
            .padding(.horizontal, 16)
            .padding(.bottom, TabDock.gap)
        }
        .ignoresSafeArea(.keyboard)
        .sheet(isPresented: $router.showsSettings) { SettingsScreen() }
        .sheet(item: $router.newMode) { PresetEditor(preset: $0, isNew: true) }
        .sheet(item: $router.newAutomation) { AutomationEditor(automation: $0, isNew: true) }
        .environment(router)
        // From widgets and Shortcuts. iOS hands widget links straight to the app, so they need no registered scheme.
        .onOpenURL { if isReady { router.open($0) } else { launchLink = $0 } }
        .task {
            isReady = true
            if let launchLink { router.open(launchLink) }
            launchLink = nil
        }
        .tint(DS.Colors.signal)
        .toggleStyle(InkToggleStyle())
        .preferredColorScheme(forcedScheme ?? appearanceMode.colorScheme)
        .macProblemAlert(isActive: !router.showsSettings)
    }

    @ViewBuilder private func content(of screen: Router.Screen) -> some View {
        switch screen {
        case .home: HomeScreen()
        case .modes: ModesScreen()
        case .effects: EffectsScreen()
        case .automations: AutomationsScreen()
        }
    }
}

/// The four screens on a floating pill of glass, and beside it the button that adds to the screen shown.
struct TabDock: View {
    @Environment(Router.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var space

    static let height: CGFloat = 56
    /// Above the Home Indicator.
    static let gap: CGFloat = 4
    /// Between the dock and what floats above it.
    static let spacing: CGFloat = 12
    /// What a screen keeps free below its content, so its end can scroll clear of the dock.
    static let reserved: CGFloat = height + gap + 16

    var body: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 10) {
                tabs
                if let create {
                    Button(action: create.action) {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(DS.Colors.ink)
                            .frame(width: Self.height, height: Self.height)
                            .contentShape(Circle())
                            .glass(in: Circle(), interactive: true, backing: DS.Colors.paper.opacity(0.42))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(!create.isEnabled)
                    .opacity(create.isEnabled ? 1 : 0.5)
                    .accessibilityLabel(create.label)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                }
            }
        }
        .animation(reduceMotion ? nil : DS.Motion.slide, value: router.screen)
        .frame(maxWidth: 440)
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(Router.Screen.allCases) { screen in
                let isChosen = router.screen == screen
                Button { router.screen = screen } label: {
                    VStack(spacing: 3) {
                        Image(systemName: screen.symbol)
                            .symbolVariant(isChosen ? .fill : .none)
                            .font(.system(size: 18, weight: .medium))
                            .frame(height: 22)
                        Text(screen.title)
                            .font(.system(size: 11, weight: isChosen ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isChosen ? DS.Colors.ink : DS.Colors.inkMutedOnGlass)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        if isChosen {
                            Capsule().fill(DS.Colors.selection).matchedGeometryEffect(id: "chosen", in: space)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(screen.title)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
                // The words stay small, so holding a tab shows it large, as in the system's bar.
                .accessibilityShowsLargeContentViewer { Label(screen.title, systemImage: screen.symbol) }
            }
        }
        .padding(4)
        .frame(height: Self.height)
        // Pictures scroll below, so the words need some paper behind them.
        .glass(in: Capsule(), backing: DS.Colors.paper.opacity(0.42))
        .sensoryFeedback(.selection, trigger: router.screen)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private var create: (label: String, isEnabled: Bool, action: () -> Void)? {
        switch router.screen {
        case .modes: ("New mode", true, { router.createMode() })
        case .automations: ("New automation", router.canCreateAutomation, { router.createAutomation() })
        case .home, .effects: nil
        }
    }
}

private struct ToastView: View {
    var toast: Router.Toast
    @Environment(Router.self) private var router

    var body: some View {
        HStack(spacing: 12) {
            Text(toast.message)
                .textRole(.secondary, weight: .medium)
                .foregroundStyle(DS.Colors.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Undo") {
                toast.undo()
                router.dismissToast()
            }
            .buttonStyle(SecondaryButtonStyle(size: .compact))
        }
        .padding(.leading, 18)
        .padding(.trailing, 10)
        .padding(.vertical, 9)
        .glass(in: RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous), backing: DS.Colors.paper.opacity(0.6))
        .frame(maxWidth: 440)
    }
}

/// Says what went wrong with the Mac. A sheet covers alerts from below it, so Settings shows its own.
private struct MacProblemAlert: ViewModifier {
    var isActive: Bool
    @State private var mac = MacLink.shared

    func body(content: Content) -> some View {
        content.alert("Your Mac", isPresented: Binding(get: { isActive && mac.problem != nil }, set: { if !$0 { mac.problem = nil } }),
                      presenting: mac.problem) { _ in
            Button("OK") {}
        } message: { Text($0.localizedStringResource) }
    }
}

extension View {
    func macProblemAlert(isActive: Bool = true) -> some View { modifier(MacProblemAlert(isActive: isActive)) }

    /// Lets the end of a screen scroll clear of the dock.
    func clearsDock() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: TabDock.reserved) }
    }
}

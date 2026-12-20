import SwiftUI

@main
struct LumiApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() { WidgetBridge.start() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .task { LumiShortcuts.updateAppShortcutParameters() }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    switch phase {
                    case .active: Lights.appBecameActive()
                    case .background: Lights.appEnteredBackground()
                    default: break
                    }
                }
        }
    }
}

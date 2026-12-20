import Carbon
import Foundation

/// Global keyboard shortcuts using Carbon HotKeys (no Accessibility permission required).
/// - Control + Option + Command + L: Toggle lights on/off
/// - Control + Option + Command + M: Toggle Movie mode
@MainActor
final class GlobalHotkeys {
    static let shared = GlobalHotkeys()

    private var toggleLightsRef: EventHotKeyRef?
    private var toggleMovieRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var onToggleLights: (() -> Void)?
    private var onToggleMovie: (() -> Void)?

    private static let signature: OSType = 0x4C554D49 // 'LUMI'

    func register(onToggleLights: @escaping () -> Void, onToggleMovie: @escaping () -> Void) {
        unregister()
        self.onToggleLights = onToggleLights
        self.onToggleMovie = onToggleMovie

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let err = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                        nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            guard err == noErr, hotKeyID.signature == GlobalHotkeys.signature else { return OSStatus(eventNotHandledErr) }
            Task { @MainActor in
                switch hotKeyID.id {
                case 1: GlobalHotkeys.shared.onToggleLights?()
                case 2: GlobalHotkeys.shared.onToggleMovie?()
                default: break
                }
            }
            return noErr
        }, 1, &eventType, nil, &handlerRef)

        guard status == noErr else { return }

        let modifiers = UInt32(controlKey | optionKey | cmdKey)
        let lightsID = EventHotKeyID(signature: Self.signature, id: 1)
        RegisterEventHotKey(UInt32(kVK_ANSI_L), modifiers, lightsID, GetApplicationEventTarget(), 0, &toggleLightsRef)

        let movieID = EventHotKeyID(signature: Self.signature, id: 2)
        RegisterEventHotKey(UInt32(kVK_ANSI_M), modifiers, movieID, GetApplicationEventTarget(), 0, &toggleMovieRef)
    }

    func unregister() {
        if let ref = toggleLightsRef { UnregisterEventHotKey(ref) }
        if let ref = toggleMovieRef { UnregisterEventHotKey(ref) }
        if let handler = handlerRef { RemoveEventHandler(handler) }
        toggleLightsRef = nil
        toggleMovieRef = nil
        handlerRef = nil
    }
}

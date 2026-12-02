import Carbon.HIToolbox
import Foundation

/// Global shortcuts through Carbon's RegisterEventHotKey. It only hears its
/// own key combinations, so it needs no Accessibility or Input Monitoring
/// permission. If another app already uses a combination, registering
/// fails and the menu shows no shortcut for it.
final class HotKey {
    struct Combo {
        let id: UInt32
        let keyCode: UInt32
        let key: String
        let label: String
    }
    /// control + option + command + B ("부장님 온다")
    static let hide = Combo(id: 1, keyCode: UInt32(kVK_ANSI_B), key: "b", label: "⌃⌥⌘B")
    /// control + option + command + W ("일할 때 모드")
    static let work = Combo(id: 2, keyCode: UInt32(kVK_ANSI_W), key: "w", label: "⌃⌥⌘W")
    static let modifiers = UInt32(controlKey | optionKey | cmdKey)

    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private static var actions: [UInt32: () -> Void] = [:]
    /// Which combinations got registered.
    private(set) var registered: Set<UInt32> = []

    init?() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            let r = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                      nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            if r == noErr { let id = hk.id; DispatchQueue.main.async { HotKey.actions[id]?() } }
            return noErr
        }, 1, &spec, nil, &handler)
        guard status == noErr else { return nil }
    }

    @discardableResult
    func add(_ c: Combo, action: @escaping () -> Void) -> Bool {
        Self.actions[c.id] = action
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: OSType(0x4D4E_4747), id: c.id) // "MNGG"
        let r = RegisterEventHotKey(c.keyCode, Self.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        guard r == noErr, let ref else { return false }
        refs.append(ref)
        registered.insert(c.id)
        return true
    }

    deinit {
        for r in refs { UnregisterEventHotKey(r) }
        if let handler { RemoveEventHandler(handler) }
    }
}

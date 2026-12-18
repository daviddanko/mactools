import CaptureAPI
import Carbon
import MacToolsCore

private let hotKeySignature: OSType = 0x434C_5054

private func carbonHotKeyHandler(_ next: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    var id = EventHotKeyID()
    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
    guard status == noErr, id.signature == hotKeySignature else { return OSStatus(eventNotHandledErr) }
    MainActor.assumeIsolated {
        CarbonHotkeyRegistrar.current?.fire()
    }
    return noErr
}

@MainActor
public final class CarbonHotkeyRegistrar: HotkeyRegistrar {
    nonisolated(unsafe) static weak var current: CarbonHotkeyRegistrar?

    private var eventHandler: EventHandlerRef?
    private var hotKey: EventHotKeyRef?
    private var registered: Shortcut?
    private var handler: (@MainActor () -> Void)?

    public init() {}

    nonisolated public static func carbonModifiers(_ modifiers: ShortcutModifiers) -> UInt32 {
        var result = 0
        if modifiers.contains(.command) { result |= cmdKey }
        if modifiers.contains(.shift) { result |= shiftKey }
        if modifiers.contains(.option) { result |= optionKey }
        if modifiers.contains(.control) { result |= controlKey }
        return UInt32(result)
    }

    public func register(_ shortcut: Shortcut, handler: @escaping @MainActor () -> Void) throws {
        guard shortcut.isValid else { throw HotkeyError.invalidShortcut }
        try installHandlerIfNeeded()
        let previous = registered
        let previousHandler = self.handler
        unregister()
        do {
            try registerHotKey(shortcut)
            registered = shortcut
            self.handler = handler
            Self.current = self
        } catch {
            if let previous, let previousHandler, (try? registerHotKey(previous)) != nil {
                registered = previous
                self.handler = previousHandler
                Self.current = self
            }
            throw error
        }
    }

    public func unregister() {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
        }
        hotKey = nil
        registered = nil
        handler = nil
    }

    fileprivate func fire() {
        handler?()
    }

    private func installHandlerIfNeeded() throws {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), carbonHotKeyHandler, 1, &spec, nil, &eventHandler)
        guard status == noErr else { throw HotkeyError.failed(status) }
    }

    private func registerHotKey(_ shortcut: Shortcut) throws {
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: hotKeySignature, id: 1)
        let status = RegisterEventHotKey(UInt32(shortcut.keyCode), Self.carbonModifiers(shortcut.modifiers), id, GetApplicationEventTarget(), 0, &ref)
        if status == OSStatus(eventHotKeyExistsErr) { throw HotkeyError.alreadyInUse }
        guard status == noErr, let ref else { throw HotkeyError.failed(status) }
        hotKey = ref
    }
}

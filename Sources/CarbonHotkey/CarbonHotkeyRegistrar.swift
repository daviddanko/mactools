import CaptureAPI
import Carbon
import MacToolsCore

private let hotKeySignature: OSType = 0x434C_5054

private func carbonHotKeyHandler(_ next: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    var id = EventHotKeyID()
    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
    guard status == noErr, id.signature == hotKeySignature else { return OSStatus(eventNotHandledErr) }
    let number = id.id
    MainActor.assumeIsolated {
        CarbonHotkeyRegistrar.registrar(number)?.fire()
    }
    return noErr
}

/// One global shortcut. Each registrar has its own number, so MacTools can
/// hold several (capture and the clipboard history) through one handler.
@MainActor
public final class CarbonHotkeyRegistrar: HotkeyRegistrar {
    private final class Weak {
        weak var value: CarbonHotkeyRegistrar?
        init(_ value: CarbonHotkeyRegistrar) { self.value = value }
    }

    nonisolated(unsafe) private static var registrars: [UInt32: Weak] = [:]
    nonisolated(unsafe) private static var eventHandler: EventHandlerRef?

    static func registrar(_ number: UInt32) -> CarbonHotkeyRegistrar? {
        registrars[number]?.value
    }

    private let number: UInt32
    private var hotKey: EventHotKeyRef?
    private var registered: Shortcut?
    private var handler: (@MainActor () -> Void)?

    /// `number` tells this shortcut from the others; each registrar needs its own.
    public init(number: UInt32 = 1) {
        self.number = number
    }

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
            Self.registrars[number] = Weak(self)
        } catch {
            if let previous, let previousHandler, (try? registerHotKey(previous)) != nil {
                registered = previous
                self.handler = previousHandler
                Self.registrars[number] = Weak(self)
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
        guard Self.eventHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        var handler: EventHandlerRef?
        let status = InstallEventHandler(GetApplicationEventTarget(), carbonHotKeyHandler, 1, &spec, nil, &handler)
        guard status == noErr else { throw HotkeyError.failed(status) }
        Self.eventHandler = handler
    }

    private func registerHotKey(_ shortcut: Shortcut) throws {
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: hotKeySignature, id: number)
        let status = RegisterEventHotKey(UInt32(shortcut.keyCode), Self.carbonModifiers(shortcut.modifiers), id, GetApplicationEventTarget(), 0, &ref)
        if status == OSStatus(eventHotKeyExistsErr) { throw HotkeyError.alreadyInUse }
        guard status == noErr, let ref else { throw HotkeyError.failed(status) }
        hotKey = ref
    }
}

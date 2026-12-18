import MacToolsCore

public enum HotkeyError: Error, Equatable {
    case invalidShortcut
    case alreadyInUse
    case failed(Int32)
}

@MainActor
public protocol HotkeyRegistrar: AnyObject {
    func register(_ shortcut: Shortcut, handler: @escaping @MainActor () -> Void) throws
    func unregister()
}

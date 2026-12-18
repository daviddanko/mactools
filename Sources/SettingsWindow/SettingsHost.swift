import MacToolsCore

public enum ShortcutProblem: Equatable, Sendable {
    case inUse
    case invalid
    case failed
}

@MainActor
public protocol SettingsHost: AnyObject {
    var settings: AppSettings { get }
    func apply(_ settings: AppSettings)
    func suspendShortcut()
    func setShortcut(_ shortcut: Shortcut) -> ShortcutProblem?
    func resumeShortcut()
    var screenRecordingAllowed: Bool { get }
    func openScreenRecordingSettings()
    var accessibilityAllowed: Bool { get }
    func openAccessibilitySettings()
}

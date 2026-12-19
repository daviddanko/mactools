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
    func suspendShortcut(_ kind: ShortcutKind)
    func setShortcut(_ shortcut: Shortcut, for kind: ShortcutKind) -> ShortcutProblem?
    func resumeShortcut(_ kind: ShortcutKind)
    var screenRecordingAllowed: Bool { get }
    func openScreenRecordingSettings()
    var accessibilityAllowed: Bool { get }
    func openAccessibilitySettings()
    /// IDs of the mice connected now, oldest first.
    var connectedMice: [String] { get }
    /// Items in the clipboard history.
    var clipboardCount: Int { get }
    /// Disk the clipboard history takes.
    var clipboardBytes: Int64 { get }
    func clearClipboardHistory()
    /// MacTools may press ⌘V in other apps, to paste from the history.
    var pasteAllowed: Bool { get }
}

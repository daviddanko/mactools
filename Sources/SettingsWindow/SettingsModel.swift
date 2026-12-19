import AppKit
import MacToolsCore
import Observation

@MainActor
@Observable
public final class SettingsModel {
    public static let needsModifier = "Needs ⌘, ⌃ or ⌥"
    public static let inUse = "Already used by another app"
    public static let failed = "Couldn't use that shortcut"

    public private(set) var settings: AppSettings
    public private(set) var isRecording = false
    public private(set) var shortcutError: String?
    public private(set) var loginStatus: LoginItemStatus
    public private(set) var loginFailed = false
    public private(set) var screenRecordingAllowed: Bool
    public private(set) var accessibilityAllowed: Bool
    public private(set) var connectedMice: [String]
    /// The sidebar page shown; it stays as it was when Settings is reopened.
    var page: SettingsPage = .general

    @ObservationIgnored private let host: any SettingsHost
    @ObservationIgnored private let loginItem: any LoginItem
    @ObservationIgnored private let build: BuildInfo
    @ObservationIgnored private let log = Log.logger("settings")

    public init(host: any SettingsHost, loginItem: any LoginItem, build: BuildInfo) {
        self.host = host
        self.loginItem = loginItem
        self.build = build
        settings = host.settings.clamped()
        loginStatus = loginItem.status
        screenRecordingAllowed = host.screenRecordingAllowed
        accessibilityAllowed = host.accessibilityAllowed
        connectedMice = host.connectedMice
    }

    /// An extra is on but can't work yet: Accessibility is off.
    public var extrasNeedAccess: Bool {
        settings.anyExtra && !accessibilityAllowed
    }

    public var version: String { build.displayString }

    public var footer: String {
        "MacTools \(build.displayString) · Screen Recording: \(screenRecordingAllowed ? "allowed" : "not allowed")"
    }

    public func refresh() {
        settings = host.settings.clamped()
        loginStatus = loginItem.status
        loginFailed = false
        screenRecordingAllowed = host.screenRecordingAllowed
        accessibilityAllowed = host.accessibilityAllowed
        connectedMice = host.connectedMice
    }

    public func beginRecording() {
        guard !isRecording else { return }
        isRecording = true
        shortcutError = nil
        host.suspendShortcut()
    }

    public func record(keyCode: UInt16, modifiers: ShortcutModifiers, isModifierKey: Bool) {
        guard isRecording else { return }
        switch ShortcutRecorder.outcome(keyCode: keyCode, modifiers: modifiers, isModifierKey: isModifierKey) {
        case .ignore:
            return
        case .cancel:
            cancelRecording()
        case .rejected:
            shortcutError = Self.needsModifier
        case .candidate(let shortcut):
            isRecording = false
            if let problem = host.setShortcut(shortcut) {
                shortcutError = switch problem {
                case .inUse: Self.inUse
                case .invalid: Self.needsModifier
                case .failed: Self.failed
                }
                return
            }
            shortcutError = nil
            update { $0.shortcut = shortcut }
        }
    }

    public func cancelRecording() {
        guard isRecording else { return }
        isRecording = false
        host.resumeShortcut()
    }

    public func windowClosed() {
        cancelRecording()
    }

    public func setLaunchAtLogin(_ on: Bool) {
        do {
            try loginItem.setEnabled(on)
            loginFailed = false
        } catch {
            loginFailed = true
            log.error("Launch at login change failed")
        }
        loginStatus = loginItem.status
        update { $0.launchAtLogin = loginStatus == .enabled }
    }

    public func setFrost(_ frost: Int) {
        update { $0.frost = frost }
    }

    public func setPreviewSeconds(_ seconds: Int) {
        update { $0.previewSeconds = seconds }
    }

    public func setShowMenuBarIcon(_ shown: Bool) {
        update { $0.showMenuBarIcon = shown }
    }

    public func setMiddleClick(_ on: Bool) {
        update { $0.middleClick = on }
    }

    public func setSpaceScroll(_ on: Bool) {
        update { $0.spaceScroll = on }
    }

    public func setWindowSwitcher(_ on: Bool) {
        update { $0.windowSwitcher = on }
    }

    public func setSmoothScroll(_ on: Bool) {
        update { $0.smoothScroll = on }
    }

    public func setScrollSpeed(_ speed: Int) {
        update { $0.scrollSpeed = speed }
    }

    public func setReverse(_ on: Bool, mouse id: String) {
        update { s in
            if let i = s.mice.firstIndex(where: { $0.id == id }) { s.mice[i].reverse = on }
        }
    }

    public func setHidden(_ hidden: Bool, mouse id: String) {
        update { s in
            if let i = s.mice.firstIndex(where: { $0.id == id }) { s.mice[i].hidden = hidden }
        }
    }

    public func showAllMice() {
        update { s in
            for i in s.mice.indices { s.mice[i].hidden = false }
        }
    }

    /// Only for a mouse not connected: a connected one would come straight back.
    public func forgetMouse(_ id: String) {
        guard !connectedMice.contains(id) else { return }
        update { $0.mice.removeAll { $0.id == id } }
    }

    static let appearancePane = URL(string: "x-apple.systempreferences:com.apple.Appearance-Settings.extension")!

    public func openAppearanceSettings() {
        _ = NSWorkspace.shared.open(Self.appearancePane)
    }

    public func openAccessibilitySettings() {
        host.openAccessibilitySettings()
    }

    public func openLoginItems() {
        loginItem.openSystemSettings()
    }

    public func openScreenRecordingSettings() {
        host.openScreenRecordingSettings()
    }

    private func update(_ change: (inout AppSettings) -> Void) {
        var next = settings
        change(&next)
        next = next.clamped()
        guard next != settings else { return }
        settings = next
        host.apply(next)
        accessibilityAllowed = host.accessibilityAllowed
    }
}

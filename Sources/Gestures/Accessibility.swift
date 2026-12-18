import ApplicationServices
import Foundation

/// Accessibility access, which the extras need: the event tap that sees clicks,
/// scrolling and keys, and raising another app's window.
///
/// From macOS 27.3 Accessibility is for assistive apps only; an app like this one
/// is allowed in Privacy & Security → System & App Protection Override instead,
/// and AXIsProcessTrusted may stay false after it is. There the tap itself is the
/// test: if macOS lets MacTools create it, access is granted.
public enum AccessibilityAccess {
    /// macOS 27.3 or later: the extras are allowed under System & App Protection Override.
    public static let usesProtectionOverride = ProcessInfo.processInfo.isOperatingSystemAtLeast(
        OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0)
    )

    /// `Privacy_Accessibility` opens the list MacTools belongs in on every
    /// version: Accessibility before 27.3, System & App Protection Override from
    /// 27.3 (checked on 27.3; the new assistive-only list is `Privacy_AccessibilityApps`).
    public static let settingsPane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    public static var granted: Bool { AXIsProcessTrusted() }

    /// Shows macOS's own prompt (once per launch at most, macOS decides).
    @discardableResult
    public static func request() -> Bool {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
}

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

    /// Apple documents no link to the override list, so 27.3 opens Privacy & Security.
    public static let settingsPane = usesProtectionOverride
        ? URL(string: "x-apple.systempreferences:com.apple.preference.security")!
        : URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    public static var granted: Bool { AXIsProcessTrusted() }

    /// Shows macOS's own prompt (once per launch at most, macOS decides).
    @discardableResult
    public static func request() -> Bool {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }
}

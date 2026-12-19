import Foundation

/// The clipboard history's settings, kept inside `AppSettings`.
public struct ClipboardSettings: Codable, Sendable, Equatable {
    public static let defaults = ClipboardSettings()
    /// How long items are kept, in months.
    public static let keepRange = 1...12

    /// Copies are remembered and ⇧⌘V opens the history.
    public var enabled: Bool
    public var shortcut: Shortcut
    /// An item pasted or copied from the history moves back to the top.
    public var moveToTop: Bool
    /// Return pastes plain text and ⇧Return keeps the formatting, rather than
    /// the other way round.
    public var preferPlainText: Bool
    /// Items older than this many months are dropped.
    public var keepMonths: Int

    public init(enabled: Bool = true, shortcut: Shortcut = .defaultClipboard, moveToTop: Bool = true, preferPlainText: Bool = false, keepMonths: Int = 3) {
        self.enabled = enabled
        self.shortcut = shortcut
        self.moveToTop = moveToTop
        self.preferPlainText = preferPlainText
        self.keepMonths = keepMonths
    }

    private enum CodingKeys: String, CodingKey { case enabled, shortcut, moveToTop, preferPlainText, keepMonths }

    /// A value missing (from a later version's removal or an earlier build) takes its default.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ClipboardSettings.defaults
        self.init(
            enabled: try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled,
            shortcut: try c.decodeIfPresent(Shortcut.self, forKey: .shortcut) ?? d.shortcut,
            moveToTop: try c.decodeIfPresent(Bool.self, forKey: .moveToTop) ?? d.moveToTop,
            preferPlainText: try c.decodeIfPresent(Bool.self, forKey: .preferPlainText) ?? d.preferPlainText,
            keepMonths: try c.decodeIfPresent(Int.self, forKey: .keepMonths) ?? d.keepMonths
        )
    }

    public func clamped() -> ClipboardSettings {
        var copy = self
        copy.keepMonths = min(max(keepMonths, Self.keepRange.lowerBound), Self.keepRange.upperBound)
        return copy
    }

    /// The oldest date an item may have and stay.
    public func cutoff(now: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .month, value: -clamped().keepMonths, to: now) ?? now
    }
}

/// The two global shortcuts MacTools registers.
public enum ShortcutKind: Sendable, Equatable {
    case capture
    case clipboard
}

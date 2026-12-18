import Foundation

public struct AppSettings: VersionedSettings {
    public static let schemaVersion = 3
    public static let defaults = AppSettings(shortcut: .defaultCapture, launchAtLogin: false, frost: 5, previewSeconds: 5)
    public static let frostRange = 0...10
    public static let previewRange = 2...10

    public var shortcut: Shortcut
    public var launchAtLogin: Bool
    public var frost: Int
    public var previewSeconds: Int
    public var showMenuBarIcon: Bool
    /// The extras, all off by default. Each needs Accessibility.
    public var middleClick: Bool
    public var spaceScroll: Bool
    public var windowSwitcher: Bool

    public init(
        shortcut: Shortcut,
        launchAtLogin: Bool,
        frost: Int,
        previewSeconds: Int,
        showMenuBarIcon: Bool = true,
        middleClick: Bool = false,
        spaceScroll: Bool = false,
        windowSwitcher: Bool = false
    ) {
        self.shortcut = shortcut
        self.launchAtLogin = launchAtLogin
        self.frost = frost
        self.previewSeconds = previewSeconds
        self.showMenuBarIcon = showMenuBarIcon
        self.middleClick = middleClick
        self.spaceScroll = spaceScroll
        self.windowSwitcher = windowSwitcher
    }

    private enum CodingKeys: String, CodingKey {
        case shortcut, launchAtLogin, frost, previewSeconds, showMenuBarIcon
        case middleClick, spaceScroll, windowSwitcher
    }

    /// Settings saved before the extras existed have no value for them: off.
    /// The old background and dim values are ignored: the backdrop is always frosted.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            shortcut: try c.decode(Shortcut.self, forKey: .shortcut),
            launchAtLogin: try c.decode(Bool.self, forKey: .launchAtLogin),
            frost: try c.decode(Int.self, forKey: .frost),
            previewSeconds: try c.decode(Int.self, forKey: .previewSeconds),
            showMenuBarIcon: try c.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? true,
            middleClick: try c.decodeIfPresent(Bool.self, forKey: .middleClick) ?? false,
            spaceScroll: try c.decodeIfPresent(Bool.self, forKey: .spaceScroll) ?? false,
            windowSwitcher: try c.decodeIfPresent(Bool.self, forKey: .windowSwitcher) ?? false
        )
    }

    public static func frost(fromOldScale old: Int) -> Int {
        min(max(Int((Double(old) * 10 / 3).rounded()), frostRange.lowerBound), frostRange.upperBound)
    }

    public static func migrate(fromVersion: Int, data: Data) -> AppSettings? {
        guard fromVersion == 1 || fromVersion == 2, let old = try? JSONDecoder().decode(OldSchema.self, from: data) else { return nil }
        return AppSettings(
            shortcut: old.shortcut,
            launchAtLogin: old.launchAtLogin,
            frost: frost(fromOldScale: old.frost),
            previewSeconds: old.previewSeconds,
            showMenuBarIcon: old.showMenuBarIcon ?? true
        ).clamped()
    }

    public func clamped() -> AppSettings {
        var copy = self
        copy.frost = min(max(frost, Self.frostRange.lowerBound), Self.frostRange.upperBound)
        copy.previewSeconds = min(max(previewSeconds, Self.previewRange.lowerBound), Self.previewRange.upperBound)
        return copy
    }
}

private struct OldSchema: Decodable {
    var shortcut: Shortcut
    var launchAtLogin: Bool
    var frost: Int
    var previewSeconds: Int
    var showMenuBarIcon: Bool?
}

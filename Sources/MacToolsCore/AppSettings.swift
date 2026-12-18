import Foundation

public enum SelectionBackground: String, Codable, Sendable {
    case frosted
    case dimmed
}

public struct AppSettings: VersionedSettings {
    public static let schemaVersion = 3
    public static let defaults = AppSettings(shortcut: .defaultCapture, launchAtLogin: false, background: .frosted, frost: 5, dim: 5, previewSeconds: 5)
    public static let frostRange = 0...10
    public static let dimRange = 0...10
    public static let previewRange = 2...10

    public var shortcut: Shortcut
    public var launchAtLogin: Bool
    public var background: SelectionBackground
    public var frost: Int
    public var dim: Int
    public var previewSeconds: Int
    public var showMenuBarIcon: Bool
    /// The extras, all off by default. Each needs Accessibility.
    public var middleClick: Bool
    public var spaceScroll: Bool
    public var windowSwitcher: Bool

    public init(
        shortcut: Shortcut,
        launchAtLogin: Bool,
        background: SelectionBackground,
        frost: Int,
        dim: Int = AppSettings.defaultDim,
        previewSeconds: Int,
        showMenuBarIcon: Bool = true,
        middleClick: Bool = false,
        spaceScroll: Bool = false,
        windowSwitcher: Bool = false
    ) {
        self.shortcut = shortcut
        self.launchAtLogin = launchAtLogin
        self.background = background
        self.frost = frost
        self.dim = dim
        self.previewSeconds = previewSeconds
        self.showMenuBarIcon = showMenuBarIcon
        self.middleClick = middleClick
        self.spaceScroll = spaceScroll
        self.windowSwitcher = windowSwitcher
    }

    private enum CodingKeys: String, CodingKey {
        case shortcut, launchAtLogin, background, frost, dim, previewSeconds, showMenuBarIcon
        case middleClick, spaceScroll, windowSwitcher
    }

    /// Settings saved before the extras existed have no value for them: off.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            shortcut: try c.decode(Shortcut.self, forKey: .shortcut),
            launchAtLogin: try c.decode(Bool.self, forKey: .launchAtLogin),
            background: try c.decode(SelectionBackground.self, forKey: .background),
            frost: try c.decode(Int.self, forKey: .frost),
            dim: try c.decode(Int.self, forKey: .dim),
            previewSeconds: try c.decode(Int.self, forKey: .previewSeconds),
            showMenuBarIcon: try c.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? true,
            middleClick: try c.decodeIfPresent(Bool.self, forKey: .middleClick) ?? false,
            spaceScroll: try c.decodeIfPresent(Bool.self, forKey: .spaceScroll) ?? false,
            windowSwitcher: try c.decodeIfPresent(Bool.self, forKey: .windowSwitcher) ?? false
        )
    }

    public static let defaultDim = 5

    public static func frost(fromOldScale old: Int) -> Int {
        min(max(Int((Double(old) * 10 / 3).rounded()), frostRange.lowerBound), frostRange.upperBound)
    }

    public static func migrate(fromVersion: Int, data: Data) -> AppSettings? {
        guard fromVersion == 1 || fromVersion == 2, let old = try? JSONDecoder().decode(OldSchema.self, from: data) else { return nil }
        return AppSettings(
            shortcut: old.shortcut,
            launchAtLogin: old.launchAtLogin,
            background: old.background,
            frost: frost(fromOldScale: old.frost),
            previewSeconds: old.previewSeconds,
            showMenuBarIcon: old.showMenuBarIcon ?? true
        ).clamped()
    }

    public func clamped() -> AppSettings {
        var copy = self
        copy.frost = min(max(frost, Self.frostRange.lowerBound), Self.frostRange.upperBound)
        copy.dim = min(max(dim, Self.dimRange.lowerBound), Self.dimRange.upperBound)
        copy.previewSeconds = min(max(previewSeconds, Self.previewRange.lowerBound), Self.previewRange.upperBound)
        return copy
    }
}

private struct OldSchema: Decodable {
    var shortcut: Shortcut
    var launchAtLogin: Bool
    var background: SelectionBackground
    var frost: Int
    var previewSeconds: Int
    var showMenuBarIcon: Bool?
}

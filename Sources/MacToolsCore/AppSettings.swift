import Foundation

public struct AppSettings: VersionedSettings {
    public static let schemaVersion = 3
    public static let defaults = AppSettings(shortcut: .defaultCapture, launchAtLogin: false, frost: 5, previewSeconds: 5)
    public static let frostRange = 0...10
    public static let previewRange = 2...10
    public static let scrollSpeedRange = 1...10

    public var shortcut: Shortcut
    public var launchAtLogin: Bool
    public var frost: Int
    public var previewSeconds: Int
    public var showMenuBarIcon: Bool
    /// The extras, all off by default. Each needs Accessibility.
    public var middleClick: Bool
    public var spaceScroll: Bool
    public var windowSwitcher: Bool
    public var smoothScroll: Bool
    /// How far one wheel notch glides with smooth scrolling, 1–10.
    public var scrollSpeed: Int
    /// Every mouse MacTools has seen, with its own scroll direction.
    public var mice: [MouseSetting]

    public init(
        shortcut: Shortcut,
        launchAtLogin: Bool,
        frost: Int,
        previewSeconds: Int,
        showMenuBarIcon: Bool = true,
        middleClick: Bool = false,
        spaceScroll: Bool = false,
        windowSwitcher: Bool = false,
        smoothScroll: Bool = false,
        scrollSpeed: Int = 5,
        mice: [MouseSetting] = []
    ) {
        self.shortcut = shortcut
        self.launchAtLogin = launchAtLogin
        self.frost = frost
        self.previewSeconds = previewSeconds
        self.showMenuBarIcon = showMenuBarIcon
        self.middleClick = middleClick
        self.spaceScroll = spaceScroll
        self.windowSwitcher = windowSwitcher
        self.smoothScroll = smoothScroll
        self.scrollSpeed = scrollSpeed
        self.mice = mice
    }

    private enum CodingKeys: String, CodingKey {
        case shortcut, launchAtLogin, frost, previewSeconds, showMenuBarIcon
        case middleClick, spaceScroll, windowSwitcher, smoothScroll, scrollSpeed, mice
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
            windowSwitcher: try c.decodeIfPresent(Bool.self, forKey: .windowSwitcher) ?? false,
            smoothScroll: try c.decodeIfPresent(Bool.self, forKey: .smoothScroll) ?? false,
            scrollSpeed: try c.decodeIfPresent(Int.self, forKey: .scrollSpeed) ?? 5,
            mice: try c.decodeIfPresent([MouseSetting].self, forKey: .mice) ?? []
        )
    }

    /// Any extra on, which all need Accessibility.
    public var anyExtra: Bool {
        middleClick || spaceScroll || windowSwitcher || smoothScroll || mice.contains(where: \.reverse)
    }

    /// Adds the connected mice not seen before, scrolling as macOS has it.
    public func remembering(_ connected: [(id: String, name: String)]) -> AppSettings {
        var copy = self
        for mouse in connected where !copy.mice.contains(where: { $0.id == mouse.id }) {
            copy.mice.append(MouseSetting(id: mouse.id, name: mouse.name, reverse: false))
        }
        return copy
    }

    /// Whether to reverse the wheel now. `connected` is oldest first: with two
    /// mice plugged in, the newer one's setting counts.
    public func reversesScroll(connected: [String]) -> Bool {
        guard let id = connected.last else { return false }
        return mice.first { $0.id == id }?.reverse ?? false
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
        copy.scrollSpeed = min(max(scrollSpeed, Self.scrollSpeedRange.lowerBound), Self.scrollSpeedRange.upperBound)
        return copy
    }
}

/// One mouse, known by its USB or Bluetooth vendor and product IDs.
public struct MouseSetting: Codable, Sendable, Equatable, Identifiable {
    /// Vendor and product ID in hex, `046D:B034`.
    public var id: String
    public var name: String
    /// Scroll the other way than macOS's Natural Scrolling setting, for this mouse's wheel only.
    public var reverse: Bool

    public init(id: String, name: String, reverse: Bool) {
        self.id = id
        self.name = name
        self.reverse = reverse
    }
}

private struct OldSchema: Decodable {
    var shortcut: Shortcut
    var launchAtLogin: Bool
    var frost: Int
    var previewSeconds: Int
    var showMenuBarIcon: Bool?
}

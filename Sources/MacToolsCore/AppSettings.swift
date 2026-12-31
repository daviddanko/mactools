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
    /// ⌘X then ⌘V moves files in Finder.
    public var finderCut: Bool
    /// A mouse's side buttons go back and forward, as ⌘[ and ⌘].
    public var sideButtons: Bool
    /// A shortcut with ← or → snaps the front window to that half of its screen.
    public var snapHalves: Bool
    /// After a snap, the other half offers the other windows to fill it.
    public var snapAssist: Bool
    /// The modifiers held with ← and → to snap.
    public var snapKeys: SnapKeys
    /// How far one wheel notch glides with smooth scrolling, 1–10.
    public var scrollSpeed: Int
    /// Every mouse MacTools has seen, with its own scroll direction.
    public var mice: [MouseSetting]
    /// The clipboard history, on by default.
    public var clipboard: ClipboardSettings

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
        finderCut: Bool = false,
        sideButtons: Bool = false,
        snapHalves: Bool = false,
        snapAssist: Bool = true,
        snapKeys: SnapKeys = .commandOption,
        scrollSpeed: Int = 5,
        mice: [MouseSetting] = [],
        clipboard: ClipboardSettings = .defaults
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
        self.finderCut = finderCut
        self.sideButtons = sideButtons
        self.snapHalves = snapHalves
        self.snapAssist = snapAssist
        self.snapKeys = snapKeys
        self.scrollSpeed = scrollSpeed
        self.mice = mice
        self.clipboard = clipboard
    }

    private enum CodingKeys: String, CodingKey {
        case shortcut, launchAtLogin, frost, previewSeconds, showMenuBarIcon
        case middleClick, spaceScroll, windowSwitcher, smoothScroll, finderCut, sideButtons, snapHalves, snapAssist, snapKeys, mice, clipboard
        /// Saved under a new name: the first build's `scrollSpeed` was on a
        /// coarser scale (20 px a step, now 12), so it starts again at 5.
        case scrollSpeed = "wheelSpeed"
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
            finderCut: try c.decodeIfPresent(Bool.self, forKey: .finderCut) ?? false,
            sideButtons: try c.decodeIfPresent(Bool.self, forKey: .sideButtons) ?? false,
            snapHalves: try c.decodeIfPresent(Bool.self, forKey: .snapHalves) ?? false,
            snapAssist: try c.decodeIfPresent(Bool.self, forKey: .snapAssist) ?? true,
            snapKeys: (try? c.decodeIfPresent(SnapKeys.self, forKey: .snapKeys)) ?? .commandOption,
            scrollSpeed: try c.decodeIfPresent(Int.self, forKey: .scrollSpeed) ?? 5,
            mice: try c.decodeIfPresent([MouseSetting].self, forKey: .mice) ?? [],
            clipboard: try c.decodeIfPresent(ClipboardSettings.self, forKey: .clipboard) ?? .defaults
        )
    }

    /// Any extra on, which all need Accessibility.
    public var anyExtra: Bool {
        middleClick || spaceScroll || windowSwitcher || smoothScroll || finderCut || sideButtons || snapHalves || mice.contains(where: \.reverses)
    }

    /// Adds the connected mice not seen before, scrolling as macOS has it.
    public func remembering(_ connected: [(id: String, name: String)]) -> AppSettings {
        var copy = self
        for mouse in connected where !copy.mice.contains(where: { $0.id == mouse.id }) {
            copy.mice.append(MouseSetting(id: mouse.id, name: mouse.name, reverse: false))
        }
        return copy
    }

    /// The connected mice set to reverse: each scroll follows the mouse it came from.
    public func reversedMice(connected: [String]) -> Set<String> {
        Set(mice.filter(\.reverses).map(\.id)).intersection(connected)
    }

    /// Whether to reverse a scroll that doesn't say which mouse made it. `connected` is oldest first: with two
    /// mice plugged in, the newer one's setting counts. A hidden device (a
    /// keyboard that says it's a mouse too) never counts.
    public func reversesScroll(connected: [String]) -> Bool {
        mouseInUse(connected: connected)?.reverses ?? false
    }

    /// The mouse whose setting counts for such a scroll: the newest connected one that
    /// isn't hidden, or nil.
    public func mouseInUse(connected: [String]) -> MouseSetting? {
        let hidden = Set(mice.filter(\.hidden).map(\.id))
        guard let id = connected.last(where: { !hidden.contains($0) }) else { return nil }
        return mice.first { $0.id == id }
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
        copy.clipboard = clipboard.clamped()
        return copy
    }
}

/// The modifiers held with ← or → to snap a window to a half.
public enum SnapKeys: String, Codable, Sendable, CaseIterable {
    case commandOption, controlOption, controlCommand

    /// "⌘⌥", for Settings.
    public var symbols: String {
        switch self {
        case .commandOption: "⌥⌘"
        case .controlOption: "⌃⌥"
        case .controlCommand: "⌃⌘"
        }
    }
}

/// One mouse, known by its USB or Bluetooth vendor and product IDs.
public struct MouseSetting: Codable, Sendable, Equatable, Identifiable {
    /// Vendor and product ID in hex, `046D:B034`.
    public var id: String
    public var name: String
    /// Scroll the other way than macOS's Natural Scrolling setting, for this mouse's wheel only.
    public var reverse: Bool
    /// Left out of Settings and ignored: for a keyboard or receiver that says
    /// it's a mouse too. It can be shown again from the list's ··· menu.
    public var hidden: Bool

    public init(id: String, name: String, reverse: Bool, hidden: Bool = false) {
        self.id = id
        self.name = name
        self.reverse = reverse
        self.hidden = hidden
    }

    /// Reverse is on and the device isn't hidden.
    public var reverses: Bool { reverse && !hidden }

    private enum CodingKeys: String, CodingKey { case id, name, reverse, hidden }

    /// Mice saved before hiding existed are shown.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(String.self, forKey: .id),
            name: try c.decode(String.self, forKey: .name),
            reverse: try c.decode(Bool.self, forKey: .reverse),
            hidden: try c.decodeIfPresent(Bool.self, forKey: .hidden) ?? false
        )
    }
}

private struct OldSchema: Decodable {
    var shortcut: Shortcut
    var launchAtLogin: Bool
    var frost: Int
    var previewSeconds: Int
    var showMenuBarIcon: Bool?
}

import Foundation

/// Recognises a three-finger tap on the trackpad, as MiddleClick does: three
/// fingers land, stay put, and all lift again quickly. Pure logic, fed one
/// frame of touches at a time, so it can be tested without a trackpad.
public struct ThreeFingerTap: Sendable {
    public static let fingers = 3
    public static let maxDuration = 0.3   // seconds from the first touch to the last lift
    public static let maxTravel: Float = 0.05 // normalised trackpad units, summed per finger

    private var start: Double?
    private var maxCount = 0
    private var origin: [Point] = []
    private var travel: Float = 0
    /// Set when the trackpad was pressed during this touch: that press already
    /// became a middle click, so the lift mustn't add another one.
    public var pressed = false

    public struct Point: Sendable, Equatable {
        public var x: Float
        public var y: Float
        public init(x: Float, y: Float) { self.x = x; self.y = y }
    }

    public init() {}

    /// Feed the touches of one frame; true when a tap just completed.
    public mutating func frame(_ touches: [Point], at time: Double) -> Bool {
        if touches.isEmpty {
            defer { reset() }
            guard let start, maxCount == Self.fingers, !pressed else { return false }
            return time - start <= Self.maxDuration && travel <= Self.maxTravel
        }
        if start == nil { start = time }
        if touches.count > maxCount {
            maxCount = touches.count
            origin = touches
            travel = 0
        } else if touches.count == origin.count {
            travel = zip(touches, origin).reduce(0) { $0 + abs($1.0.x - $1.1.x) + abs($1.0.y - $1.1.y) }
        }
        return false
    }

    private mutating func reset() {
        start = nil
        maxCount = 0
        origin = []
        travel = 0
        pressed = false
    }
}

/// Turns ⌃ + scroll into one Space to the left or right per notch, with the
/// cooldowns from the Hammerspoon script it replaces: 0.4 s between steps, or
/// 0.15 s when the wheel is flicked hard. A hard flick is a big delta, or a
/// wheel's notches coming less than `spinGap` apart, so spinning the wheel
/// runs through the Spaces however small macOS makes each notch. Micro-drift
/// from smooth scrolling is ignored.
public struct SpaceScrollGate: Sendable {
    public enum Step: Sendable, Equatable { case left, right }

    public static let normalCooldown = 0.4
    public static let fastCooldown = 0.15
    public static let fastSpeed = 2.0
    public static let drift = 0.2
    /// Notches closer than this (about 16 a second) mean the wheel is spinning.
    public static let spinGap = 0.06

    private var lastStep = -Double.infinity
    private var lastNotch = -Double.infinity

    public init() {}

    /// `delta` is the vertical scroll (positive = up); `notch` says it's a
    /// wheel's own notch rather than a glide made of one. Returns the step to
    /// take, or nil to just swallow the event.
    public mutating func step(delta: Double, at now: Double, notch: Bool = false) -> Step? {
        let speed = abs(delta)
        guard speed > Self.drift else { return nil }
        let spinning = notch && now - lastNotch < Self.spinGap
        if notch { lastNotch = now }
        let cooldown = speed > Self.fastSpeed || spinning ? Self.fastCooldown : Self.normalCooldown
        guard now - lastStep >= cooldown else { return nil }
        lastStep = now
        return delta > 0 ? .left : .right
    }
}

/// Moves a selection through the window switcher's list, wrapping around.
public struct SwitcherCursor: Sendable, Equatable {
    public private(set) var index: Int
    public let count: Int

    /// Starts on the second item: one ⌘Tab goes to the window you were in before.
    public init(count: Int) {
        self.count = count
        index = count > 1 ? 1 : 0
    }

    public mutating func next() { if count > 0 { index = (index + 1) % count } }
    public mutating func previous() { if count > 0 { index = (index - 1 + count) % count } }
    /// Jumps to an item, as the mouse does when it moves over an icon.
    public mutating func select(_ i: Int) { if (0..<count).contains(i) { index = i } }
}

/// The ⌘Tab panel's geometry, measured from macOS 27's own app switcher (in
/// points, on a 1470 × 956 pt screen): 104 pt icons on 120 pt highlight squares
/// 14 pt apart, 28 pt to the sides and 27.5 pt above and below them, a 56 pt
/// corner, centred on the screen. A window title under the name adds its line
/// above the icons too, so the row stays in the middle. Icons shrink when the row would not fit.
public struct SwitcherStrip: Sendable, Equatable {
    public static let fullIcon: Double = 104
    public static let minIcon: Double = 32
    public static let inset: Double = 8
    public static let gap: Double = 14
    public static let padding: Double = 28
    public static let verticalPadding: Double = 27.5
    public static let labelWidth: Double = 360
    /// How far a label keeps from the panel's sides, clear of its round corners.
    public static let labelMargin: Double = 26

    public let count: Int
    public let icon: Double

    /// `available`: the widest the panel may be.
    public init(count: Int, available: Double) {
        self.count = max(count, 1)
        let n = Double(self.count)
        let fit = (available - 2 * Self.padding + Self.gap) / n - Self.gap - 2 * Self.inset
        icon = min(Self.fullIcon, max(Self.minIcon, fit.rounded(.down)))
    }

    /// One highlight square.
    public var cell: Double { icon + 2 * Self.inset }
    public var width: Double { Double(count) * cell + Double(count - 1) * Self.gap + 2 * Self.padding }

    /// The icon under `x` points from the panel's left edge, or nil outside
    /// the row; a click in a gap goes to the nearer icon.
    public func index(atX x: Double) -> Int? {
        guard x >= Self.padding, x <= width - Self.padding else { return nil }
        let i = Int(((x - Self.padding + Self.gap / 2) / (cell + Self.gap)).rounded(.down))
        return min(max(i, 0), count - 1)
    }

    /// Centre of the selected icon's label: always right under its icon, the
    /// first and last too.
    public func labelCenter(index: Int) -> Double {
        Self.padding + Double(index) * (cell + Self.gap) + cell / 2
    }

    /// The widest a label can be and still sit centred under its icon inside
    /// the panel (at most `labelWidth`): longer text is cut in the middle
    /// rather than moved off centre. Under the first or last icon that's
    /// about the icon's own width.
    public func labelRoom(index: Int) -> Double {
        let centre = labelCenter(index: index)
        let half = min(centre, width - centre) - Self.labelMargin
        return min(Self.labelWidth, 2 * half)
    }

    /// The window title shows under the app name only when its app has more
    /// than one window in the list; otherwise the label is the app name, as
    /// macOS's switcher shows it.
    public static func showsTitle<ID: Hashable>(owners: [ID], index: Int) -> Bool {
        guard owners.indices.contains(index) else { return false }
        let owner = owners[index]
        return owners.lazy.filter { $0 == owner }.count > 1
    }
}

/// Which windows the ⌘Tab switcher lists. Some apps keep a window nobody sees
/// (Plex has one beside its real window): such a window is in the window list
/// but not in the app's Accessibility windows, and when off screen it is on no
/// Space. A window is shown when Accessibility lists it, when its app is hidden,
/// or, off screen, when it is on some Space (another Space, or full screen).
/// `nil` means the answer could not be had. Plex in the background often gives
/// no Accessibility answer, so then the Space decides: a window off screen and
/// on no Space is left out; with no answer at all the window is shown.
public enum SwitcherFilter {
    public static func shows(onScreen: Bool, inAccessibility: Bool?, onSomeSpace: Bool?, appHidden: Bool) -> Bool {
        if appHidden { return true }
        guard let inAccessibility else { return onScreen || onSomeSpace != false }
        if inAccessibility { return true }
        if onScreen { return false }
        return onSomeSpace ?? true
    }
}

/// Smooth scrolling for a mouse wheel, modelled on Mac Mouse Fix's default
/// (Smoothness Regular, Speed Medium): a lone notch goes a set distance in
/// pixels, 60 at the default speed; notches coming quickly go further, up to
/// twice as far at about 65 a second, rising evenly with the notches per
/// second. The distance is handed out frame by frame, quickly at first and
/// then easing off, so the page glides there. Turning the wheel the other way
/// drops what's left. Pure logic, so it can be tested without a mouse.
public struct ScrollGlide: Sendable {
    /// One lone notch goes `speed` × this many pixels: 85 at the default 5,
    /// as far as one notch goes with Mac Mouse Fix (4 rows of a list where
    /// 60 went under 3).
    public static let pixelsPerSpeed = 17.0
    /// Notches further apart than this are each on their own: no speed-up.
    public static let slowGap = 0.16
    /// Notches this close together go `maxBoost` × as far.
    public static let fastGap = 0.015
    public static let maxBoost = 2.0
    /// Time constant of the ease-out: about 95 % of the way there after 3 × this.
    public static let easing = 0.075
    /// Pixels in one line, for the line fields of a scroll event (macOS's own figure).
    public static let pixelsPerLine: Int64 = 10

    /// How much further a notch goes, `gap` seconds after the one before.
    public static func boost(gap: Double) -> Double {
        guard gap < slowGap else { return 1 }
        let slowest = 1 / slowGap, fastest = 1 / fastGap
        let rate = 1 / max(gap, 1e-6)
        return 1 + (maxBoost - 1) * min(1, (rate - slowest) / (fastest - slowest))
    }

    public struct Axis: Sendable, Equatable {
        var remaining = 0.0
        var carry = 0.0
        var lastNotch = -Double.infinity
        var lastDirection = 0.0
        /// Pixels not yet matched by whole lines (negative once overpaid), and
        /// which way lines round, set by the first.
        var linePixels: Int64 = 0
        var lineDirection: Int64 = 0

        mutating func add(_ notches: Int64, distance: Double, at now: Double) {
            guard notches != 0 else { return }
            let direction = notches > 0 ? 1.0 : -1.0
            if remaining * direction < 0 {
                remaining = 0
                carry = 0
                linePixels = 0
                lineDirection = 0
            }
            let boost = direction == lastDirection ? ScrollGlide.boost(gap: now - lastNotch) : 1
            lastNotch = now
            lastDirection = direction
            remaining += direction * distance * boost
        }

        mutating func step(_ dt: Double) -> Int32 {
            var move = remaining * (1 - exp(-dt / ScrollGlide.easing))
            if abs(remaining - move) < 0.5 { move = remaining }
            remaining -= move
            carry += move
            let whole = remaining == 0 ? carry.rounded() : carry.rounded(.towardZero)
            carry = remaining == 0 ? 0 : carry - whole
            return Int32(whole)
        }

        /// The line delta to go with `pixels`: a tenth of it, rounded away
        /// from zero with the difference carried to the next, as Mac Mouse
        /// Fix does. Apps that read lines (browsers, Electron) then scroll as
        /// far as the pixels say.
        mutating func lines(for pixels: Int32) -> Int64 {
            guard pixels != 0 else { return 0 }
            if lineDirection == 0 { lineDirection = pixels > 0 ? 1 : -1 }
            let owed = linePixels + Int64(pixels)
            let per = ScrollGlide.pixelsPerLine
            // Whole numbers only, so the lines add up exactly: ceil going up, floor going down.
            var whole = owed / per
            if lineDirection > 0, owed % per > 0 { whole += 1 }
            if lineDirection < 0, owed % per < 0 { whole -= 1 }
            linePixels = owed - whole * per
            return whole
        }

        var isIdle: Bool { remaining == 0 }
    }

    /// One frame's scroll: pixels, and the matching whole lines.
    public struct Frame: Sendable, Equatable {
        public var x: Int32
        public var y: Int32
        public var linesX: Int64
        public var linesY: Int64
        public var isEmpty: Bool { x == 0 && y == 0 }
    }

    public private(set) var x = Axis()
    public private(set) var y = Axis()
    /// Settings' scroll speed, 1–10; applies from the next notch.
    public var speed: Int

    public init(speed: Int = 5) {
        self.speed = speed
    }

    /// Pixels one lone notch scrolls.
    public var pixelsPerNotch: Double { Double(speed) * Self.pixelsPerSpeed }

    /// `dx`, `dy`: the wheel's direction this event, positive = right / up.
    public mutating func add(dx: Int64, dy: Int64, at now: Double) {
        x.add(dx.signum(), distance: pixelsPerNotch, at: now)
        y.add(dy.signum(), distance: pixelsPerNotch, at: now)
    }

    /// What to scroll this frame, `dt` seconds after the last one.
    public mutating func step(_ dt: Double) -> Frame {
        let px = x.step(dt), py = y.step(dt)
        return Frame(x: px, y: py, linesX: x.lines(for: px), linesY: y.lines(for: py))
    }

    public var isIdle: Bool { x.isIdle && y.isIdle }

    public mutating func stop() { self = ScrollGlide(speed: speed) }
}

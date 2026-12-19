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

/// The window switcher's order: windows used recently first, newest first,
/// then the rest in the order given (front to back on screen).
public enum SwitcherOrder {
    public static func mostRecentFirst<T>(_ items: [T], recent: [UInt32], id: (T) -> UInt32) -> [T] {
        var rank: [UInt32: Int] = [:]
        for (i, r) in recent.enumerated() where rank[r] == nil { rank[r] = i }
        return items.enumerated().sorted { a, b in
            switch (rank[id(a.element)], rank[id(b.element)]) {
            case let (x?, y?): x < y
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): a.offset < b.offset
            }
        }.map(\.element)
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

/// Smooth scrolling for a mouse wheel, as Mac Mouse Fix does it by default
/// (Smoothness High, Speed Medium; numbers from its source, `ScrollConfig`,
/// `ScrollAnalyzer` and `Scroll.m`):
///  - a lone notch goes 90 px at the default speed;
///  - notches coming quickly go further, rising evenly with the notches per
///    second from 6.25 a second (160 ms apart) to twice as far at 66.7 a
///    second (15 ms apart), the time between notches averaged over the last
///    three;
///  - "fast scroll": a flick of three or more notches that follows another
///    flick within 600 ms, the wheel turning at 12 notches a second or more,
///    counts up; from the third such flick each goes further, 1.33 ×, then
///    2 ×, 3.4 ×, 6.2 × and on.
/// The distance is handed out frame by frame, quickly at first and then
/// easing off, so the page glides there. Turning the wheel the other way
/// drops what's left. Pure logic, so it can be tested without a mouse.
public struct ScrollGlide: Sendable {
    /// One lone notch goes `speed` × this many pixels: 90 at the default 5,
    /// Mac Mouse Fix's Medium speed.
    public static let pixelsPerSpeed = 18.0
    /// Notches further apart than this are each on their own: no speed-up.
    public static let slowGap = 0.16
    /// Notches this close together go `maxBoost` × as far.
    public static let fastGap = 0.015
    public static let maxBoost = 2.0
    /// A flick: at least this many notches after its first, each within `slowGap`.
    public static let flickNotches = 2
    /// Flicks further apart than this don't add up.
    public static let flickGap = 0.6
    /// Nor do flicks while the wheel turns slower than this, in notches a second.
    public static let flickRate = 12.0
    /// Time constant of the ease-out: about 95 % of the way there after 3 × this.
    public static let easing = 0.075
    /// Pixels in one line, for the line fields of a scroll event (macOS's own figure).
    public static let pixelsPerLine: Int64 = 10

    /// How much further a notch goes when notches come `gap` seconds apart.
    public static func boost(gap: Double) -> Double {
        guard gap < slowGap else { return 1 }
        let slowest = 1 / slowGap, fastest = 1 / fastGap
        let rate = 1 / max(gap, fastGap)
        return 1 + (maxBoost - 1) * min(1, (rate - slowest) / (fastest - slowest))
    }

    /// How much further a notch goes after `flicks` flicks in a row: Mac
    /// Mouse Fix's `ScrollSpeedupCurve(swipeThreshold: 2, initialSpeedup:
    /// 1.33, exponentialSpeedup: 7.5)`, taken at `flicks + 1`.
    public static func fastScroll(flicks: Int) -> Double {
        let threshold = 2.0, initial = 1.33, exponential = 7.5, base = 1.1
        let x = Double(flicks + 1)
        guard x >= threshold else { return 1 }
        let a = (initial - 1) / (pow(base, exponential) - 1)
        return min(a * pow(base, (x - threshold) * exponential) + 1 - a, 100_000)
    }

    /// Keeps count of a wheel's notches as Mac Mouse Fix's `ScrollAnalyzer`
    /// does: the time between them, averaged, and the flicks in a row.
    public struct Notches: Sendable, Equatable {
        var previous = -Double.infinity
        var direction = 0.0
        /// Notches in this flick after its first.
        var inFlick = 0
        var flicks = 0
        var sequenceNotches = 0
        var sequenceStart = 0.0
        var gaps: [Double] = []

        /// A notch: the averaged time since the ones before (nil for the first
        /// of a flick), and the flicks in a row.
        mutating func add(direction: Double, at now: Double) -> (gap: Double?, flicks: Int) {
            if direction != self.direction {
                self = Notches()
                self.direction = direction
            }
            let gap = max(now - previous, 0.001)
            sequenceNotches += 1
            if gap > ScrollGlide.slowGap {
                var counts = inFlick >= ScrollGlide.flickNotches && gap <= ScrollGlide.flickGap
                if counts { counts = Double(sequenceNotches) / (now - sequenceStart) >= ScrollGlide.flickRate }
                if counts {
                    flicks += 1
                } else {
                    flicks = 0
                    sequenceStart = now
                    sequenceNotches = 0
                }
                inFlick = 0
            } else {
                inFlick += 1
            }
            previous = now
            if inFlick == 0 {
                // Primed with the slowest gap, as Mac Mouse Fix does at Smoothness High.
                gaps = [ScrollGlide.slowGap]
                return (nil, flicks)
            }
            gaps.append(gap)
            if gaps.count > 3 { gaps.removeFirst() }
            return (gaps.reduce(0, +) / Double(gaps.count), flicks)
        }
    }

    public struct Axis: Sendable, Equatable {
        var remaining = 0.0
        var carry = 0.0
        var notches = Notches()
        /// Pixels not yet matched by whole lines (negative once overpaid), and
        /// which way lines round, set by the first.
        var linePixels: Int64 = 0
        var lineDirection: Int64 = 0

        mutating func add(_ count: Int64, distance: Double, at now: Double) {
            guard count != 0 else { return }
            let direction = count > 0 ? 1.0 : -1.0
            if remaining * direction < 0 {
                remaining = 0
                carry = 0
                linePixels = 0
                lineDirection = 0
            }
            let (gap, flicks) = notches.add(direction: direction, at: now)
            let factor = ScrollGlide.boost(gap: gap ?? ScrollGlide.slowGap) * ScrollGlide.fastScroll(flicks: flicks)
            remaining += direction * distance * factor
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

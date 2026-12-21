import CoreGraphics

public enum SnapSide: Equatable, Sendable {
    case left, right

    var other: SnapSide { self == .left ? .right : .left }
}

/// What a snap key does to a window, as on Windows: an unsnapped window
/// takes that half; the other arrow puts a snapped window back as it was
/// (or snaps it to the other half when MacTools didn't snap it); the same
/// arrow again carries it to the next screen that way, on its near half.
enum SnapMove: Equatable {
    case snap(SnapSide, screen: Int)
    case restore
    case none
}

enum TileAction: Hashable {
    case left, right, restore
}

enum SnapLogic {
    /// How far off a frame may be and still count as filling a half: apps
    /// that size in steps (Terminal) stop a little short.
    static let tolerance: CGFloat = 12

    /// One half of a screen's visible area (top-left origin, as Accessibility
    /// has it); the right half takes the odd point.
    static func half(_ side: SnapSide, of visible: CGRect) -> CGRect {
        let left = (visible.width / 2).rounded(.down)
        return side == .left
            ? CGRect(x: visible.minX, y: visible.minY, width: left, height: visible.height)
            : CGRect(x: visible.minX + left, y: visible.minY, width: visible.width - left, height: visible.height)
    }

    /// The half a frame fills, if it fills one.
    static func side(of frame: CGRect, in visible: CGRect) -> SnapSide? {
        [SnapSide.left, .right].first { close(frame, half($0, of: visible)) }
    }

    static func close(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.maxX - b.maxX) <= tolerance && abs(a.maxY - b.maxY) <= tolerance
    }

    /// `screen` indexes the screens from left to right.
    static func move(pressed: SnapSide, snapped: SnapSide?, canRestore: Bool, screen: Int, screens: Int) -> SnapMove {
        guard let snapped else { return .snap(pressed, screen: screen) }
        if snapped != pressed {
            return canRestore ? .restore : .snap(pressed, screen: screen)
        }
        let next = pressed == .right ? screen + 1 : screen - 1
        guard (0..<screens).contains(next) else { return .none }
        return .snap(pressed.other, screen: next)
    }

    /// Whether a window under a drag was moved, not resized: same size, new
    /// place.
    static func isMove(from start: CGRect, to now: CGRect) -> Bool {
        abs(now.width - start.width) <= 1 && abs(now.height - start.height) <= 1
            && (abs(now.minX - start.minX) >= 2 || abs(now.minY - start.minY) >= 2)
    }

    /// A snapped window dragged away gets its old size back, as on Windows:
    /// its top stays put and the cursor keeps its place across the title bar.
    static func unsnapped(_ size: CGSize, from frame: CGRect, cursor: CGPoint) -> CGRect {
        let across = frame.width > 0 ? min(max((cursor.x - frame.minX) / frame.width, 0), 1) : 0.5
        return CGRect(x: (cursor.x - across * size.width).rounded(), y: frame.minY, width: size.width, height: size.height)
    }

    /// A window of `size` in the middle of a screen's visible area, no larger
    /// than it.
    static func centered(_ size: CGSize, in visible: CGRect) -> CGRect {
        let width = min(size.width, visible.width)
        let height = min(size.height, visible.height)
        return CGRect(x: (visible.midX - width / 2).rounded(), y: (visible.midY - height / 2).rounded(), width: width, height: height)
    }

    /// Which of macOS's tiling items a menu item is, from its shortcut:
    /// ⌃ alone (Accessibility's control and no-command bits; the fn key has
    /// none) with ←, → or R. Arrows come as a virtual key, a menu glyph or
    /// AppKit's private-use character, depending on the app.
    static func tileAction(modifiers: Int?, key: Int?, glyph: Int?, char: String?) -> TileAction? {
        guard let modifiers, modifiers & 0x0F == 0x0C else { return nil }
        if key == 123 || glyph == 0x64 || char == "\u{F702}" { return .left }
        if key == 124 || glyph == 0x65 || char == "\u{F703}" { return .right }
        if char?.uppercased() == "R" { return .restore }
        return nil
    }

    /// Snap Assist's cards: how many columns and how wide a card's 16:10
    /// picture is. Cards keep a comfortable size (220 points, 180 for many
    /// windows), up to four across, and shrink only when that doesn't fit in
    /// `room`. A cell is the picture plus `extra` around and under it.
    static func assistGrid(count: Int, room: CGSize, gap: CGFloat, extra: CGSize) -> (columns: Int, width: CGFloat) {
        let count = max(count, 1)
        let preferred: CGFloat = count <= 4 ? 220 : 180
        let wanted = count == 3 ? 3 : min(count, count <= 4 ? 2 : count <= 9 ? 3 : 4)
        func fit(_ columns: Int) -> CGFloat {
            let rows = CGFloat((count + columns - 1) / columns)
            let fromWidth = (room.width - CGFloat(columns - 1) * gap) / CGFloat(columns) - extra.width
            let fromHeight = ((room.height - (rows - 1) * gap) / rows - extra.height) * 1.6
            return min(preferred, fromWidth, fromHeight)
        }
        var best = (columns: wanted, width: fit(wanted))
        if best.width < preferred {
            for columns in (1...count).reversed() where fit(columns) > best.width {
                best = (columns, fit(columns))
            }
        }
        return (best.columns, max(100, best.width).rounded(.down))
    }

    /// Smooth to a stop: fast at first, slowing into place.
    static func easeOut(_ t: Double) -> Double {
        let t = min(max(t, 0), 1)
        return 1 - pow(1 - t, 3)
    }

    /// The frame `t` of the way from `a` to `b`, in whole points.
    static func between(_ a: CGRect, _ b: CGRect, at t: Double) -> CGRect {
        func mix(_ x: CGFloat, _ y: CGFloat) -> CGFloat { (x + (y - x) * t).rounded() }
        return CGRect(x: mix(a.minX, b.minX), y: mix(a.minY, b.minY), width: mix(a.width, b.width), height: mix(a.height, b.height))
    }
}

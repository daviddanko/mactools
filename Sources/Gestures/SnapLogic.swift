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

    /// Columns for `count` cards in a box, so each card is as large as it
    /// can be with a 16:10 picture.
    static func columns(count: Int, in size: CGSize) -> Int {
        guard count > 1 else { return 1 }
        var best = 1
        var bestWidth: CGFloat = 0
        for columns in 1...count {
            let rows = (count + columns - 1) / columns
            let width = min(size.width / CGFloat(columns), size.height / CGFloat(rows) * 1.6)
            if width > bestWidth {
                bestWidth = width
                best = columns
            }
        }
        return best
    }
}

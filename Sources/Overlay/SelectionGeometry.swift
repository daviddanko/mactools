import CoreGraphics

public enum SelectionGeometry {
    public static let minimumSide: CGFloat = 4

    public static func rect(from start: CGPoint, to end: CGPoint, in bounds: CGRect) -> CGRect {
        let raw = CGRect(x: min(start.x, end.x), y: min(start.y, end.y), width: abs(end.x - start.x), height: abs(end.y - start.y))
        let clamped = raw.intersection(bounds)
        return clamped.isNull ? .zero : clamped
    }

    /// A text selection: the I-beam is aimed at the middle of a line, so the
    /// rect reaches `reach` above and below the drag to take whole lines.
    public static func textRect(from start: CGPoint, to end: CGPoint, reach: CGFloat, in bounds: CGRect) -> CGRect {
        let raw = CGRect(x: min(start.x, end.x), y: min(start.y, end.y) - reach, width: abs(end.x - start.x), height: abs(end.y - start.y) + reach * 2)
        let clamped = raw.intersection(bounds)
        return clamped.isNull ? .zero : clamped
    }

    public static func isUsable(_ rect: CGRect) -> Bool {
        rect.width >= minimumSide && rect.height >= minimumSide
    }
}

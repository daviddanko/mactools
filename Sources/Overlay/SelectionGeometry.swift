import CoreGraphics

public enum SelectionGeometry {
    public static let minimumSide: CGFloat = 4

    public static func rect(from start: CGPoint, to end: CGPoint, in bounds: CGRect) -> CGRect {
        let raw = CGRect(x: min(start.x, end.x), y: min(start.y, end.y), width: abs(end.x - start.x), height: abs(end.y - start.y))
        let clamped = raw.intersection(bounds)
        return clamped.isNull ? .zero : clamped
    }

    public static func isUsable(_ rect: CGRect) -> Bool {
        rect.width >= minimumSide && rect.height >= minimumSide
    }
}

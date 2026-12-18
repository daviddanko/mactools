import CoreGraphics
import Foundation

public struct Stroke: Annotation, Equatable {
    public let id: UUID
    public var points: [CGPoint]
    public var color: StyleColor
    public var width: CGFloat

    public init(id: UUID = UUID(), points: [CGPoint], color: StyleColor, width: CGFloat) {
        self.id = id
        self.points = points
        self.color = color
        self.width = width
    }

    public var bounds: CGRect {
        guard let first = points.first else { return .null }
        var rect = CGRect(origin: first, size: .zero)
        for point in points.dropFirst() {
            rect = rect.union(CGRect(origin: point, size: .zero))
        }
        return rect.insetBy(dx: -width / 2, dy: -width / 2)
    }

    public func draw(in context: CGContext, source: CGImage) {
        guard let first = points.first else { return }
        context.saveGState()
        defer { context.restoreGState() }
        if points.count == 1 {
            context.setFillColor(color.cgColor)
            context.fillEllipse(in: CGRect(x: first.x - width / 2, y: first.y - width / 2, width: width, height: width))
            return
        }
        context.addPath(Self.smoothPath(points))
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.strokePath()
    }

    static func smoothPath(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.move(to: points[0])
        if points.count == 2 {
            path.addLine(to: points[1])
            return path
        }
        path.addLine(to: midpoint(points[0], points[1]))
        for index in 1..<(points.count - 1) {
            path.addQuadCurve(to: midpoint(points[index], points[index + 1]), control: points[index])
        }
        path.addLine(to: points[points.count - 1])
        return path
    }

    private static func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }
}

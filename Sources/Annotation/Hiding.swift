import CoreGraphics
import Foundation

public struct Redaction: Annotation, Equatable {
    public let id: UUID
    public var start: CGPoint
    public var end: CGPoint
    public var constrained: Bool
    public var pixelsPerPoint: CGFloat

    public init(id: UUID = UUID(), start: CGPoint, end: CGPoint, constrained: Bool, pixelsPerPoint: CGFloat) {
        self.id = id
        self.start = start
        self.end = end
        self.constrained = constrained
        self.pixelsPerPoint = pixelsPerPoint
    }

    public var box: CGRect { ShapeGeometry.box(from: start, to: end, square: constrained) }
    public var bounds: CGRect { box }
    public var minimumDrag: CGFloat { 3 * pixelsPerPoint }

    public func draw(in context: CGContext, source: CGImage) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setFillColor(Style.red.cgColor)
        context.fill(box)
    }
}

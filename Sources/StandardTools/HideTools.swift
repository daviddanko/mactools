import Annotation
import CoreGraphics
import ToolAPI

public struct RedactTool: Tool {
    public static let descriptor = ToolDescriptor(id: ToolID(rawValue: "redact"), name: "Redact", symbol: "rectangle.inset.filled", key: "x", summary: "Covers an area with solid black. Safe for secrets.")

    public init() {}

    public func begin(at point: CGPoint, style: Style, modifiers: ToolModifiers) -> any Annotation {
        Redaction(start: point, end: point, constrained: modifiers.contains(.shift), pixelsPerPoint: style.pixelsPerPoint)
    }

    public func update(_ annotation: any Annotation, to point: CGPoint, modifiers: ToolModifiers) -> any Annotation {
        guard var redaction = annotation as? Redaction else { return annotation }
        redaction.end = point
        redaction.constrained = modifiers.contains(.shift)
        return redaction
    }

    public func finish(_ annotation: any Annotation) -> (any Annotation)? {
        guard let redaction = annotation as? Redaction,
              hypot(redaction.end.x - redaction.start.x, redaction.end.y - redaction.start.y) >= redaction.minimumDrag,
              redaction.box.width >= 1, redaction.box.height >= 1 else { return nil }
        return redaction
    }
}

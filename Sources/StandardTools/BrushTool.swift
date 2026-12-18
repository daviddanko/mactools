import Annotation
import CoreGraphics
import ToolAPI

public struct BrushTool: Tool {
    public static let descriptor = ToolDescriptor(id: ToolID(rawValue: "brush"), name: "Pen", symbol: "pencil.tip", key: "p", summary: "Draw freehand. A click leaves a dot.")
    static let minimumStep: CGFloat = 0.5

    public init() {}

    public func begin(at point: CGPoint, style: Style, modifiers: ToolModifiers) -> any Annotation {
        Stroke(points: [point], color: style.color, width: style.lineWidth)
    }

    public func update(_ annotation: any Annotation, to point: CGPoint, modifiers: ToolModifiers) -> any Annotation {
        guard var stroke = annotation as? Stroke else { return annotation }
        if let last = stroke.points.last, hypot(point.x - last.x, point.y - last.y) < Self.minimumStep {
            return stroke
        }
        stroke.points.append(point)
        return stroke
    }

    public func finish(_ annotation: any Annotation) -> (any Annotation)? {
        annotation as? Stroke
    }
}

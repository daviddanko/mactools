import Annotation
import CoreGraphics
import ToolAPI

enum ShapeToolBehavior {
    static func begin(_ kind: ShapeKind, at point: CGPoint, style: Style, modifiers: ToolModifiers) -> any Annotation {
        Shape(kind: kind, start: point, end: point, constrained: modifiers.contains(.shift), color: style.color, width: style.lineWidth, pixelsPerPoint: style.pixelsPerPoint)
    }

    static func update(_ annotation: any Annotation, to point: CGPoint, modifiers: ToolModifiers) -> any Annotation {
        guard var shape = annotation as? Shape else { return annotation }
        shape.end = point
        shape.constrained = modifiers.contains(.shift)
        return shape
    }

    static func finish(_ annotation: any Annotation) -> (any Annotation)? {
        guard let shape = annotation as? Shape else { return nil }
        guard hypot(shape.end.x - shape.start.x, shape.end.y - shape.start.y) >= shape.minimumDrag else { return nil }
        return shape
    }
}

public struct RectangleTool: Tool {
    public static let descriptor = ToolDescriptor(id: ToolID(rawValue: "rectangle"), name: "Rectangle", symbol: "rectangle", key: "r", summary: "Drag a box. Hold Shift for a square.")

    public init() {}

    public func begin(at point: CGPoint, style: Style, modifiers: ToolModifiers) -> any Annotation {
        ShapeToolBehavior.begin(.rectangle, at: point, style: style, modifiers: modifiers)
    }

    public func update(_ annotation: any Annotation, to point: CGPoint, modifiers: ToolModifiers) -> any Annotation {
        ShapeToolBehavior.update(annotation, to: point, modifiers: modifiers)
    }

    public func finish(_ annotation: any Annotation) -> (any Annotation)? {
        ShapeToolBehavior.finish(annotation)
    }
}

public struct ArrowTool: Tool {
    public static let descriptor = ToolDescriptor(id: ToolID(rawValue: "arrow"), name: "Arrow", symbol: "arrow.up.right", key: "a", summary: "Drag from tail to tip. Hold Shift for 45° steps.")

    public init() {}

    public func begin(at point: CGPoint, style: Style, modifiers: ToolModifiers) -> any Annotation {
        ShapeToolBehavior.begin(.arrow, at: point, style: style, modifiers: modifiers)
    }

    public func update(_ annotation: any Annotation, to point: CGPoint, modifiers: ToolModifiers) -> any Annotation {
        ShapeToolBehavior.update(annotation, to: point, modifiers: modifiers)
    }

    public func finish(_ annotation: any Annotation) -> (any Annotation)? {
        ShapeToolBehavior.finish(annotation)
    }
}

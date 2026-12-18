import Annotation
import CoreGraphics
import Testing
import ToolAPI
@testable import StandardTools

@Suite struct ShapeToolTests {
    let style = Style(pixelsPerPoint: 2)

    @Test func rectangleDragBuildsShape() throws {
        let tool = RectangleTool()
        let a = tool.update(tool.begin(at: .zero, style: style, modifiers: []), to: CGPoint(x: 40, y: 20), modifiers: [])
        let shape = try #require(tool.finish(a) as? Shape)
        #expect(shape.kind == .rectangle)
        #expect(shape.box == CGRect(x: 0, y: 0, width: 40, height: 20))
        #expect(shape.width == 5)
        #expect(shape.color == Style.red)
    }

    @Test func shortShapeDragIsDiscarded() {
        let tool = ArrowTool()
        let start = tool.begin(at: .zero, style: style, modifiers: [])
        #expect(tool.finish(tool.update(start, to: CGPoint(x: 5, y: 0), modifiers: [])) == nil)
        #expect(tool.finish(tool.update(start, to: CGPoint(x: 7, y: 0), modifiers: [])) != nil)
    }

    @Test func shiftSquaresTheRectangle() throws {
        let tool = RectangleTool()
        let a = tool.update(tool.begin(at: .zero, style: style, modifiers: []), to: CGPoint(x: 40, y: 20), modifiers: [.shift])
        #expect(try #require(a as? Shape).box.size == CGSize(width: 40, height: 40))
    }

    @Test func eachToolMakesItsKind() {
        let tools: [(any Tool, ShapeKind)] = [(RectangleTool(), .rectangle), (ArrowTool(), .arrow)]
        for (tool, kind) in tools {
            #expect((tool.begin(at: .zero, style: style, modifiers: []) as? Shape)?.kind == kind)
        }
    }

    @Test func registryWithAllToolsHasUniqueKeys() throws {
        let registry = try ToolRegistry([BrushTool(), ArrowTool(), RectangleTool(), RedactTool()])
        #expect(registry.tool(forKey: "a")?.descriptor.id == ArrowTool.descriptor.id)
        #expect(registry.tool(forKey: "p")?.descriptor.id == BrushTool.descriptor.id)
        #expect(registry.descriptors.map(\.name) == ["Pen", "Arrow", "Rectangle", "Redact"])
    }
}

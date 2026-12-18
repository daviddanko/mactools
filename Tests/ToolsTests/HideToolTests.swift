import Annotation
import CoreGraphics
import Testing
import ToolAPI
@testable import StandardTools

@Suite struct HideToolTests {
    @Test func redactIsX() {
        #expect(RedactTool.descriptor.key == "x")
    }

    @Test func shortHideDragIsDiscarded() {
        let style = Style(pixelsPerPoint: 1)
        for tool in [RedactTool() as any Tool] {
            let start = tool.begin(at: .zero, style: style, modifiers: [])
            #expect(tool.finish(tool.update(start, to: CGPoint(x: 2, y: 0), modifiers: [])) == nil)
            #expect(tool.finish(tool.update(start, to: CGPoint(x: 20, y: 10), modifiers: [])) != nil)
        }
    }

    @Test func flatHideDragIsDiscarded() {
        let style = Style(pixelsPerPoint: 1)
        for tool in [RedactTool() as any Tool] {
            let start = tool.begin(at: .zero, style: style, modifiers: [])
            #expect(tool.finish(tool.update(start, to: CGPoint(x: 20, y: 0), modifiers: [])) == nil)
            #expect(tool.finish(tool.update(start, to: CGPoint(x: 20, y: 0), modifiers: [.shift])) != nil)
        }
    }

    @Test func shiftSquaresTheRedaction() throws {
        let tool = RedactTool()
        let a = tool.update(tool.begin(at: .zero, style: Style(pixelsPerPoint: 1), modifiers: []), to: CGPoint(x: 40, y: 20), modifiers: [.shift])
        #expect(try #require(a as? Redaction).box.size == CGSize(width: 40, height: 40))
    }
}

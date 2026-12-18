import Annotation
import CoreGraphics
import Testing
import ToolAPI
@testable import StandardTools

@Suite struct BrushToolTests {
    let style = Style(pixelsPerPoint: 2)

    @Test func brushBuildsStrokeWithStyle() throws {
        let b = BrushTool()
        var a = b.begin(at: CGPoint(x: 1, y: 1), style: style, modifiers: [])
        a = b.update(a, to: CGPoint(x: 5, y: 1), modifiers: [])
        let s = try #require(b.finish(a) as? Stroke)
        #expect(s.points == [CGPoint(x: 1, y: 1), CGPoint(x: 5, y: 1)])
        #expect(s.width == 5)
        #expect(s.color == Style.red)
    }

    @Test func brushSkipsSubPixelMoves() throws {
        let b = BrushTool()
        let a = b.update(b.begin(at: CGPoint(x: 1, y: 1), style: style, modifiers: []), to: CGPoint(x: 1.2, y: 1), modifiers: [])
        #expect(try #require(a as? Stroke).points.count == 1)
    }

    @Test func singlePointIsKept() throws {
        let b = BrushTool()
        let s = try #require(b.finish(b.begin(at: CGPoint(x: 3, y: 4), style: style, modifiers: [])) as? Stroke)
        #expect(s.points == [CGPoint(x: 3, y: 4)])
    }
}

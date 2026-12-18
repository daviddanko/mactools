import CoreGraphics
import Testing
@testable import Annotation

@Suite struct ShapeRenderTests {
    let white = TestImages.solid(width: 100, height: 50)
    let red: [UInt8] = [255, 42, 31]
    let blank: [UInt8] = [255, 255, 255]

    func shape(_ kind: ShapeKind, _ start: CGPoint, _ end: CGPoint) -> Shape {
        Shape(kind: kind, start: start, end: end, constrained: false, color: Style.red, width: 4, pixelsPerPoint: 1)
    }

    @Test func rectangleStrokesItsEdge() throws {
        let out = try #require(Renderer.flatten(white, annotations: [shape(.rectangle, CGPoint(x: 10, y: 10), CGPoint(x: 90, y: 40))]))
        #expect(TestImages.rgb(out, x: 50, y: 10) == red)
        #expect(TestImages.rgb(out, x: 50, y: 25) == blank)
    }

    @Test func arrowHeadIsOpen() throws {
        let out = try #require(Renderer.flatten(white, annotations: [shape(.arrow, CGPoint(x: 10, y: 25), CGPoint(x: 90, y: 25))]))
        #expect(TestImages.rgb(out, x: 85, y: 25) == red)
        #expect(TestImages.rgb(out, x: 78, y: 28) == blank)
        #expect(TestImages.rgb(out, x: 93, y: 25) == blank)
        #expect(TestImages.rgb(out, x: 50, y: 40) == blank)
    }
}

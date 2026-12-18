import CoreGraphics
import Testing
@testable import Annotation

@Suite struct HidingRenderTests {
    let source = TestImages.twoTone(width: 40, height: 20)

    @Test func redactionIsSolidRed() throws {
        let out = try #require(Renderer.flatten(source, annotations: [Redaction(start: CGPoint(x: 5, y: 5), end: CGPoint(x: 30, y: 15), constrained: false, pixelsPerPoint: 1)]))
        #expect(TestImages.rgb(out, x: 6, y: 6) == [255, 42, 31])
        #expect(TestImages.rgb(out, x: 29, y: 14) == [255, 42, 31])
        #expect(TestImages.rgb(out, x: 35, y: 18) == TestImages.rgb(source, x: 35, y: 18))
    }
}

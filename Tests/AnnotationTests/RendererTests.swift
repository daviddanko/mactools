import CoreGraphics
import Testing
@testable import Annotation

@Suite struct RendererTests {
    let white = TestImages.solid(width: 100, height: 50)

    @Test func flattenKeepsSizeAndColourSpace() throws {
        let p3 = CGColorSpace(name: CGColorSpace.displayP3)!
        let out = try #require(Renderer.flatten(TestImages.solid(width: 64, height: 32, space: p3), annotations: []))
        #expect(out.width == 64 && out.height == 32)
        #expect(out.colorSpace?.name == CGColorSpace.displayP3)
    }

    @Test func strokeLandsOnExpectedPixels() throws {
        let out = try #require(Renderer.flatten(white, annotations: [Stroke(points: [CGPoint(x: 10, y: 10), CGPoint(x: 90, y: 10)], color: Style.red, width: 5)]))
        #expect(TestImages.rgb(out, x: 50, y: 10) == [255, 42, 31])
        #expect(TestImages.rgb(out, x: 50, y: 30) == [255, 255, 255])
    }

    @Test func clickMakesADot() throws {
        let out = try #require(Renderer.flatten(white, annotations: [Stroke(points: [CGPoint(x: 20, y: 20)], color: Style.red, width: 6)]))
        #expect(TestImages.rgb(out, x: 20, y: 20) == [255, 42, 31])
        #expect(TestImages.rgb(out, x: 30, y: 20) == [255, 255, 255])
    }

    @Test func flattenWithoutAnnotationsIsTheSource() throws {
        let source = TestImages.twoTone(width: 40, height: 20)
        let out = try #require(Renderer.flatten(source, annotations: []))
        for (x, y) in [(2, 2), (30, 2), (2, 18), (30, 18), (19, 9), (20, 10)] {
            #expect(TestImages.rgb(out, x: x, y: y) == TestImages.rgb(source, x: x, y: y))
        }
    }

    @Test func smoothedStrokeCoversItsMiddlePoint() throws {
        let out = try #require(Renderer.flatten(white, annotations: [Stroke(points: [CGPoint(x: 10, y: 40), CGPoint(x: 50, y: 40), CGPoint(x: 90, y: 40)], color: StyleColor(hex: 0x4A90E2), width: 6)]))
        #expect(TestImages.rgb(out, x: 50, y: 40) == [74, 144, 226])
    }
}

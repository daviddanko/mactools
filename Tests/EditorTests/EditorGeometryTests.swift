import CoreGraphics
import Testing
@testable import Editor

@Suite struct EditorGeometryTests {
    let visible = CGRect(x: 0, y: 0, width: 1500, height: 1000)

    @Test func smallImageAtOneToOne() {
        let l = EditorGeometry.layout(imagePoints: CGSize(width: 400, height: 300), visibleFrame: visible)
        #expect(l.windowFrame == CGRect(x: 290, y: 300, width: 920, height: 400))
        #expect(l.imageRect == CGRect(x: 260, y: 22, width: 400, height: 300))
    }

    @Test func largeImageScalesToFit() {
        let l = EditorGeometry.layout(imagePoints: CGSize(width: 2552, height: 1276), visibleFrame: visible)
        #expect(l.imageRect.size == CGSize(width: 1276, height: 638))
        #expect(l.windowFrame.size == CGSize(width: 1320, height: 738))
    }

    @Test func tallImageScalesToFit() {
        let l = EditorGeometry.layout(imagePoints: CGSize(width: 396, height: 1584), visibleFrame: visible)
        #expect(abs(l.imageRect.width - 195) < 0.001 && abs(l.imageRect.height - 780) < 0.001)
        #expect(abs(l.windowFrame.width - 920) < 0.001 && abs(l.windowFrame.height - 880) < 0.001)
    }

    @Test func viewPointMapsToImagePixel() {
        #expect(EditorGeometry.imagePixel(for: CGPoint(x: 50, y: 25), viewSize: CGSize(width: 200, height: 100), imagePixels: CGSize(width: 400, height: 200)) == CGPoint(x: 100, y: 150))
    }
}

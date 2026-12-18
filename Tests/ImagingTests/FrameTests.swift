import CoreGraphics
import Testing
@testable import Imaging

@Suite struct FrameTests {
    @Test func globalRectOffsetsByScreenOrigin() {
        let frame = Frame(image: TestImages.solid(width: 4, height: 4), pointSize: CGSize(width: 2, height: 2), displayID: 2, screenFrame: CGRect(x: 1512, y: -200, width: 1920, height: 1080))
        #expect(frame.globalRect(CGRect(x: 10, y: 20, width: 30, height: 40)) == CGRect(x: 1522, y: -180, width: 30, height: 40))
    }
}

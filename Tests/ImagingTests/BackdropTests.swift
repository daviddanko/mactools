import MacToolsCore
import CoreGraphics
import Testing
@testable import Imaging

@Suite struct BackdropTests {
    @Test func backdropKeepsSizeAndColourSpace() {
        let p3 = CGColorSpace(name: CGColorSpace.displayP3)!
        let output = Backdrop.render(TestImages.solid(width: 64, height: 32, space: p3), strength: 4, pixelsPerPoint: 2)
        #expect(output?.width == 64)
        #expect(output?.height == 32)
        #expect(output?.colorSpace?.name == CGColorSpace.displayP3)
    }

    @Test func frostZeroDoesNotBlur() throws {
        let output = try #require(Backdrop.render(TestImages.blackLeftWhiteRight(width: 64, height: 8), strength: 0, pixelsPerPoint: 2))
        #expect(TestImages.redChannel(output, x: 31, y: 4) < 8)
        #expect(TestImages.redChannel(output, x: 32, y: 4) > 180)
    }

    @Test func frostBlursTheEdge() throws {
        let output = try #require(Backdrop.render(TestImages.blackLeftWhiteRight(width: 64, height: 8), strength: 4, pixelsPerPoint: 2))
        #expect(TestImages.redChannel(output, x: 31, y: 4) > 8)
    }
}

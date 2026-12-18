import MacToolsCore
import CoreGraphics
import Testing
@testable import Imaging

@Suite struct BackdropTests {
    @Test(arguments: [SelectionBackground.frosted, .dimmed])
    func backdropKeepsSizeAndColourSpace(_ background: SelectionBackground) {
        let p3 = CGColorSpace(name: CGColorSpace.displayP3)!
        let output = Backdrop.render(TestImages.solid(width: 64, height: 32, space: p3), background: background, strength: 4, pixelsPerPoint: 2)
        #expect(output?.width == 64)
        #expect(output?.height == 32)
        #expect(output?.colorSpace?.name == CGColorSpace.displayP3)
    }

    @Test func dimmedIsDarker() throws {
        let input = TestImages.solid(width: 16, height: 16, gray: 0.5)
        let output = try #require(Backdrop.render(input, background: .dimmed, strength: 5, pixelsPerPoint: 2))
        #expect(TestImages.redChannel(output, x: 8, y: 8) < TestImages.redChannel(input, x: 8, y: 8))
    }

    @Test func moreDimIsDarker() throws {
        let input = TestImages.solid(width: 16, height: 16, gray: 0.5)
        let light = try #require(Backdrop.render(input, background: .dimmed, strength: 2, pixelsPerPoint: 2))
        let dark = try #require(Backdrop.render(input, background: .dimmed, strength: 10, pixelsPerPoint: 2))
        #expect(TestImages.redChannel(dark, x: 8, y: 8) < TestImages.redChannel(light, x: 8, y: 8))
    }

    @Test func frostZeroDoesNotBlur() throws {
        let output = try #require(Backdrop.render(TestImages.blackLeftWhiteRight(width: 64, height: 8), background: .frosted, strength: 0, pixelsPerPoint: 2))
        #expect(TestImages.redChannel(output, x: 31, y: 4) < 8)
        #expect(TestImages.redChannel(output, x: 32, y: 4) > 180)
    }

    @Test func frostBlursTheEdge() throws {
        let output = try #require(Backdrop.render(TestImages.blackLeftWhiteRight(width: 64, height: 8), background: .frosted, strength: 4, pixelsPerPoint: 2))
        #expect(TestImages.redChannel(output, x: 31, y: 4) > 8)
    }
}

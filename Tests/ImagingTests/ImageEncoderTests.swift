import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Imaging

@Suite struct ImageEncoderTests {
    @Test func pngHasSignatureAndSize() throws {
        let data = try #require(ImageEncoder.png(TestImages.solid(width: 12, height: 7)))
        #expect(data.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let decoded = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(decoded.width == 12)
        #expect(decoded.height == 7)
    }

    @Test func jpegHasJPEGMagic() throws {
        let data = try #require(ImageEncoder.jpeg(TestImages.solid(width: 8, height: 4)))
        #expect(data.prefix(3) == Data([0xFF, 0xD8, 0xFF]))
    }

    @Test func encodeFollowsTheFormat() throws {
        let image = TestImages.solid(width: 8, height: 4)
        let png = try #require(ImageEncoder.encode(image, as: .png))
        let jpeg = try #require(ImageEncoder.encode(image, as: .jpeg))
        #expect(png.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
        #expect(jpeg.prefix(2) == Data([0xFF, 0xD8]))
    }

    @Test func formatValues() {
        #expect(ImageFormat.jpeg.fileExtension == "jpg")
        #expect(ImageFormat.png.fileExtension == "png")
        #expect(ImageFormat.png.title == "PNG")
        #expect(ImageFormat.jpeg.title == "JPEG")
        #expect(ImageFormat.allCases == [.png, .jpeg])
    }
}

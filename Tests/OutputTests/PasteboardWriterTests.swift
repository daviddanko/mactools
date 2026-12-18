import AppKit
import Testing
@testable import Output

enum TestImage {
    static func solid(width: Int, height: Int) -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(colorSpace: space, components: [1, 0, 0, 1])!)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }
}

@Suite struct PasteboardWriterTests {
    @Test @MainActor func writesPNGAndClearsOldContents() {
        let board = NSPasteboard(name: NSPasteboard.Name("mactools-test-\(UUID().uuidString)"))
        board.clearContents()
        board.setString("old", forType: .string)
        #expect(PasteboardWriter.copyPNG(TestImage.solid(width: 8, height: 4), to: board))
        #expect(board.string(forType: .string) == nil)
        #expect(board.data(forType: .png)?.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
        board.releaseGlobally()
    }
}

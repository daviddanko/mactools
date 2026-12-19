import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = CGSize(width: 560, height: 380)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
        green: CGFloat((hex >> 8) & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255,
        alpha: alpha
    )
}

func drawCentered(_ text: String, size fontSize: CGFloat, weight: CGFloat, alpha: CGFloat, topY: CGFloat, in context: CGContext) {
    let traits = [kCTFontWeightTrait: weight] as CFDictionary
    let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontTraitsAttribute: traits] as CFDictionary)
    let base = CTFontCreateUIFontForLanguage(.system, fontSize, nil)!
    let font = CTFontCreateCopyWithAttributes(base, fontSize, nil, descriptor)
    let attributed = NSAttributedString(string: text, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color(0x1d1d1f, alpha),
    ])
    let line = CTLineCreateWithAttributedString(attributed)
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    context.textPosition = CGPoint(x: (size.width - width) / 2, y: size.height - topY)
    CTLineDraw(line, context)
}

func drawBackground(scale: CGFloat) -> CGImage? {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(color(0xf5f5f7))
    context.fill(CGRect(origin: .zero, size: size))

    let y = size.height - 190
    let start = CGPoint(x: 222, y: y)
    let end = CGPoint(x: 338, y: y)
    context.setStrokeColor(color(0x1d1d1f, 0.3))
    context.setLineWidth(3)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.move(to: start)
    context.addLine(to: end)
    context.move(to: CGPoint(x: end.x - 12, y: y + 11))
    context.addLine(to: end)
    context.addLine(to: CGPoint(x: end.x - 12, y: y - 11))
    context.strokePath()

    drawCentered("Drag MacTools to Applications", size: 15, weight: 0.3, alpha: 0.9, topY: 305, in: context)
    drawCentered("First open: System Settings → Privacy & Security → Open Anyway", size: 11, weight: 0, alpha: 0.55, topY: 333, in: context)
    return context.makeImage()
}

func writePNG(_ image: CGImage, to url: URL, scale: CGFloat) -> Bool {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
    let dpi = 72 * scale
    CGImageDestinationAddImage(destination, image, [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi] as CFDictionary)
    return CGImageDestinationFinalize(destination)
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make-dmg-background.swift <output folder>\n".utf8))
    exit(2)
}
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for (scale, name) in [(CGFloat(1), "background.png"), (CGFloat(2), "background@2x.png")] {
    guard let image = drawBackground(scale: scale), writePNG(image, to: folder.appendingPathComponent(name), scale: scale) else {
        FileHandle.standardError.write(Data("could not write \(name)\n".utf8))
        exit(1)
    }
}

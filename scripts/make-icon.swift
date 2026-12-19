import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// MacTools: three blades fanned from one pivot on a midnight tile: the
/// back one blue, the middle one white, the front one amber. The
/// design is on a 100-unit grid with y pointing down; the tile is 10…90.
/// .github/icon.svg draws the same for the README: change both together.
let pivot = CGPoint(x: 32, y: 70)
let blade = CGRect(x: 27.5, y: 26, width: 9, height: 44)
let bladeAngles: [CGFloat] = [10, 40, 70]

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
        green: CGFloat((hex >> 8) & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255,
        alpha: alpha
    )
}

func drawIcon(pixels: Int) -> CGImage? {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    let side = CGFloat(pixels)
    let unit = side / 100
    // Work in design units with y down from here on.
    context.translateBy(x: 0, y: side)
    context.scaleBy(x: unit, y: -unit)

    let body = CGRect(x: 10, y: 10, width: 80, height: 80)
    let radius: CGFloat = 80 * 0.2237
    let shape = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)

    context.saveGState()
    context.addPath(shape)
    context.clip()
    let tile = CGGradient(colorsSpace: space, colors: [color(0x22345a), color(0x0c1426)] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(tile, start: CGPoint(x: 50, y: 10), end: CGPoint(x: 50, y: 90), options: [])
    context.restoreGState()

    let edge: CGFloat = 0.8
    context.addPath(CGPath(roundedRect: body.insetBy(dx: edge / 2, dy: edge / 2), cornerWidth: radius - edge / 2, cornerHeight: radius - edge / 2, transform: nil))
    context.setStrokeColor(color(0xffffff, 0.16))
    context.setLineWidth(edge)
    context.strokePath()

    let bladePath = CGPath(roundedRect: blade, cornerWidth: blade.width / 2, cornerHeight: blade.width / 2, transform: nil)
    let blue = CGGradient(colorsSpace: space, colors: [color(0x8cc0ff), color(0x3d7dff)] as CFArray, locations: [0, 1])!
    let amber = CGGradient(colorsSpace: space, colors: [color(0xffd36b), color(0xff9a1a)] as CFArray, locations: [0, 1])!
    for (index, angle) in bladeAngles.enumerated() {
        context.saveGState()
        context.translateBy(x: pivot.x, y: pivot.y)
        context.rotate(by: angle * .pi / 180)
        context.translateBy(x: -pivot.x, y: -pivot.y)
        context.setShadow(offset: CGSize(width: 0, height: 0.6), blur: 2, color: color(0x000000, 0.3))
        context.addPath(bladePath)
        if index == 1 {
            context.setFillColor(color(0xffffff, 0.72))
            context.fillPath()
        } else {
            let gradient = index == 0 ? blue : amber
            context.setFillColor(color(index == 0 ? 0x3d7dff : 0xff9a1a))
            context.fillPath()
            context.setShadow(offset: .zero, blur: 0, color: nil)
            context.addPath(bladePath)
            context.clip()
            context.drawLinearGradient(gradient, start: CGPoint(x: blade.midX, y: blade.minY), end: CGPoint(x: blade.midX, y: blade.maxY), options: [])
        }
        context.restoreGState()
    }

    let pin = CGRect(x: pivot.x - 5.5, y: pivot.y - 5.5, width: 11, height: 11)
    context.setFillColor(color(0x0c1426))
    context.fillEllipse(in: pin)
    context.setStrokeColor(color(0xffffff))
    context.setLineWidth(2.2)
    context.strokeEllipse(in: pin)
    return context.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) -> Bool {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
    CGImageDestinationAddImage(destination, image, nil)
    return CGImageDestinationFinalize(destination)
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make-icon.swift <out.iconset>\n".utf8))
    exit(2)
}
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
        guard let image = drawIcon(pixels: points * scale), writePNG(image, to: folder.appendingPathComponent(name)) else {
            FileHandle.standardError.write(Data("failed to write \(name)\n".utf8))
            exit(1)
        }
    }
}
print("Wrote \(folder.path)")

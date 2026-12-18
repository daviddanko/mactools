import CoreGraphics

enum TestImages {
    static func solid(width: Int, height: Int, gray: CGFloat = 0.5, space: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!) -> CGImage {
        draw(width: width, height: height, space: space) { context in
            context.setFillColor(CGColor(colorSpace: space, components: [gray, gray, gray, 1])!)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    static func blackLeftWhiteRight(width: Int, height: Int) -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        return draw(width: width, height: height, space: space) { context in
            context.setFillColor(CGColor(colorSpace: space, components: [0, 0, 0, 1])!)
            context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
            context.setFillColor(CGColor(colorSpace: space, components: [1, 1, 1, 1])!)
            context.fill(CGRect(x: width / 2, y: 0, width: width - width / 2, height: height))
        }
    }

    static func redChannel(_ image: CGImage, x: Int, y: Int) -> UInt8 {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return pixels[(y * image.width + x) * 4]
    }

    private static func draw(width: Int, height: Int, space: CGColorSpace, _ body: (CGContext) -> Void) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        body(context)
        return context.makeImage()!
    }
}

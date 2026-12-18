import CoreGraphics

public enum Renderer {
    public static func draw(_ annotations: [any Annotation], in context: CGContext, imageSize: CGSize, source: CGImage) {
        for annotation in annotations {
            annotation.draw(in: context, source: source)
        }
    }

    public static func flatten(_ source: CGImage, annotations: [any Annotation]) -> CGImage? {
        let space = source.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(
            data: nil,
            width: source.width,
            height: source.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let size = CGSize(width: source.width, height: source.height)
        context.draw(source, in: CGRect(origin: .zero, size: size))
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        draw(annotations, in: context, imageSize: size, source: source)
        return context.makeImage()
    }
}

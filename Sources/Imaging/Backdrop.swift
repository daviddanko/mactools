import MacToolsCore
import CoreGraphics
import CoreImage

public enum Backdrop {
    public static let frostExposure: Double = -0.45
    public static let frostSaturation: Double = 1.2
    public static let frostStep: Double = 0.3

    public static func render(_ image: CGImage, strength: Int, pixelsPerPoint: CGFloat) -> CGImage? {
        let space = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        let source = CIImage(cgImage: image)
        var blurred = source
        if strength > 0 {
            blurred = source.clampedToExtent()
                .applyingGaussianBlur(sigma: Double(strength) * frostStep * Double(pixelsPerPoint))
                .cropped(to: source.extent)
        }
        let result = blurred
            .applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: frostExposure])
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: frostSaturation])
        let context = CIContext(options: [.outputColorSpace: space])
        return context.createCGImage(result, from: source.extent, format: .RGBA8, colorSpace: space)
    }
}

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum ImageEncoder {
    public static func png(_ image: CGImage) -> Data? {
        write(image, type: .png, properties: nil)
    }

    public static func jpeg(_ image: CGImage, quality: CGFloat = 0.9) -> Data? {
        write(image, type: .jpeg, properties: [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    }

    public static func encode(_ image: CGImage, as format: ImageFormat) -> Data? {
        switch format {
        case .png: png(image)
        case .jpeg: jpeg(image)
        }
    }

    private static func write(_ image: CGImage, type: UTType, properties: CFDictionary?) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, properties)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}

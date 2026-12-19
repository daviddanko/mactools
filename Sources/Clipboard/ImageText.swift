import Foundation
import ImageIO
import Imaging

/// Reads the words in a copied image so the history's search finds them.
/// Runs once per image, in the background, one image at a time: on Apple
/// silicon a screenshot takes well under a second, mostly on the Neural
/// Engine, and nothing runs while no image is waiting.
enum ImageText {
    /// Images larger than this many pixels on their long side are read at
    /// this size: text that small isn't worth the time.
    static let maxPixels = 4096

    /// The image's lines of text, top to bottom; empty when there are none
    /// or the file can't be read.
    static func recognize(at url: URL) -> String {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return "" }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return "" }
        return TextRecognizer.text(in: image)
    }
}

import CoreGraphics
import Vision

/// Reads the text in an image, on this Mac (Vision), top to bottom. Slow
/// enough (a fraction of a second) to run off the main thread.
public enum TextRecognizer {
    /// The lines of text, joined by newlines; empty when there are none.
    public static func text(in image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        guard (try? handler.perform([request])) != nil else { return "" }
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return lines.joined(separator: "\n")
    }
}

import AppKit
import Imaging

@MainActor
public enum PasteboardWriter {
    @discardableResult
    public static func copyPNG(_ image: CGImage, to pasteboard: NSPasteboard = .general) -> Bool {
        guard let data = ImageEncoder.png(image) else { return false }
        return copy(png: data, to: pasteboard)
    }

    @discardableResult
    public static func copy(png data: Data, to pasteboard: NSPasteboard = .general) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setData(data, forType: .png)
    }
}

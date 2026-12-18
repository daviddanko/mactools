import ActionAPI
import AppKit
import MacToolsCore
import Imaging

@MainActor
public final class CopyAction: EditorAction {
    public let id = "copy"
    public let title = "Copy"
    public let symbol = "doc.on.doc"

    private let pasteboard: NSPasteboard
    private let log = Log.logger("output")

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public func perform(image: CGImage, context: ActionContext) async -> ActionResult {
        guard let png = ImageEncoder.png(image) else {
            log.error("Copy failed: PNG encoding")
            return .stay
        }
        let ok = PasteboardWriter.copy(png: png, to: pasteboard)
        log.info("Copied edited \(image.width, privacy: .public)×\(image.height, privacy: .public) px, \(png.count / 1024, privacy: .public) KB, ok \(ok, privacy: .public)")
        return ok ? .close : .stay
    }
}

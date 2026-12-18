import ActionAPI
import AppKit
import MacToolsCore
import Imaging

/// ⌘S: writes the marked-up image as a PNG straight into Downloads, with no
/// dialog, under a dated name that never overwrites an earlier file.
@MainActor
public final class SaveAction: EditorAction {
    public let id = "save"
    public let title = "Save"
    public let symbol = "square.and.arrow.down"

    private let folder: @MainActor () -> URL?
    private let now: @MainActor () -> Date
    private let failed: @MainActor (NSWindow?) -> Void
    private let log = Log.logger("output")

    public init(folder: @escaping @MainActor () -> URL? = SaveAction.downloads, now: @escaping @MainActor () -> Date = Date.init, failed: @escaping @MainActor (NSWindow?) -> Void = SaveAction.showFailure) {
        self.folder = folder
        self.now = now
        self.failed = failed
    }

    public static func downloads() -> URL? {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
    }

    public static func showFailure(_ window: NSWindow?) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Couldn't save the image"
        alert.informativeText = "MacTools couldn't write the file to your Downloads folder."
        if let window {
            alert.beginSheetModal(for: window, completionHandler: nil)
        } else {
            alert.runModal()
        }
    }

    public func perform(image: CGImage, context: ActionContext) async -> ActionResult {
        guard let folder = folder(), let data = ImageEncoder.encode(image, as: .png) else {
            log.error("Save failed: no Downloads folder or PNG encoding")
            failed(context.window)
            return .stay
        }
        let url = SaveName.unique(SaveName.make(date: now()), ext: ImageFormat.png.fileExtension, in: folder)
        do {
            try data.write(to: url, options: .withoutOverwriting)
        } catch {
            log.error("Save failed: write error")
            failed(context.window)
            return .stay
        }
        log.info("Saved PNG \(image.width, privacy: .public)×\(image.height, privacy: .public) px, \(data.count / 1024, privacy: .public) KB")
        return .close
    }
}

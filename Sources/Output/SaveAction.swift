import ActionAPI
import AppKit
import MacToolsCore
import Imaging

@MainActor
public protocol SaveDestination: AnyObject {
    func choose(suggestedName: String, format: ImageFormat, window: NSWindow?) async -> (url: URL, format: ImageFormat)?
    func cancel()
}

@MainActor
public final class SaveAction: EditorAction {
    public let id = "save"
    public let title = "Save"
    public let symbol = "square.and.arrow.down"

    private let destination: any SaveDestination
    private let now: @MainActor () -> Date
    private let failed: @MainActor (NSWindow?) -> Void
    private let log = Log.logger("output")

    public init(destination: any SaveDestination = SavePanelDestination(), now: @escaping @MainActor () -> Date = Date.init, failed: @escaping @MainActor (NSWindow?) -> Void = SaveAction.showFailure) {
        self.destination = destination
        self.now = now
        self.failed = failed
    }

    public static func showFailure(_ window: NSWindow?) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Couldn't save the image"
        alert.informativeText = "MacTools couldn't write the file. Try another folder or name."
        if let window {
            alert.beginSheetModal(for: window, completionHandler: nil)
        } else {
            alert.runModal()
        }
    }

    public func cancel() {
        destination.cancel()
    }

    public func perform(image: CGImage, context: ActionContext) async -> ActionResult {
        let name = SaveName.make(date: now()) + "." + ImageFormat.png.fileExtension
        guard let choice = await destination.choose(suggestedName: name, format: .png, window: context.window) else {
            log.info("Save cancelled")
            return .stay
        }
        guard let data = ImageEncoder.encode(image, as: choice.format) else {
            log.error("Save failed: \(choice.format.title, privacy: .public) encoding")
            failed(context.window)
            return .stay
        }
        do {
            try data.write(to: choice.url)
        } catch {
            log.error("Save failed: write error")
            failed(context.window)
            return .stay
        }
        log.info("Saved \(choice.format.title, privacy: .public) \(image.width, privacy: .public)×\(image.height, privacy: .public) px, \(data.count / 1024, privacy: .public) KB")
        return .close
    }
}

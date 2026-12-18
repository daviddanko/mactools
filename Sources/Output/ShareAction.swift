import ActionAPI
import AppKit
import MacToolsCore
import Imaging

@MainActor
public final class ShareAction: NSObject, EditorAction {
    public let id = "share"
    public let title = "Share"
    public let symbol = "square.and.arrow.up"

    private let present: @MainActor (NSSharingServicePicker, NSView) -> Void
    private var pending: CheckedContinuation<ActionResult, Never>?
    private var picker: NSSharingServicePicker?
    private weak var window: NSWindow?
    private let log = Log.logger("output")

    public init(present: @escaping @MainActor (NSSharingServicePicker, NSView) -> Void = ShareAction.showPicker) {
        self.present = present
        super.init()
    }

    public static func showPicker(_ picker: NSSharingServicePicker, _ anchor: NSView) {
        picker.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
    }

    static func item(for image: CGImage, pixelsPerPoint: CGFloat) -> NSImage? {
        guard let data = ImageEncoder.png(image), let item = NSImage(data: data) else { return nil }
        let scale = pixelsPerPoint > 0 ? pixelsPerPoint : 1
        item.size = CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
        return item
    }

    public func perform(image: CGImage, context: ActionContext) async -> ActionResult {
        guard let anchor = context.anchor else { return .stay }
        if pending != nil {
            log.info("Share replaced an unfinished share")
            finish(.stay)
        }
        guard let item = Self.item(for: image, pixelsPerPoint: context.pixelsPerPoint) else {
            log.error("Share failed: PNG encoding")
            return .stay
        }
        let picker = NSSharingServicePicker(items: [item])
        picker.delegate = self
        self.picker = picker
        window = context.window
        log.info("Share menu opened for \(image.width, privacy: .public)×\(image.height, privacy: .public) px")
        return await withCheckedContinuation { continuation in
            pending = continuation
            present(picker, anchor)
        }
    }

    public func cancel() {
        finish(.stay)
    }

    private func finish(_ result: ActionResult) {
        guard let pending else { return }
        self.pending = nil
        picker = nil
        pending.resume(returning: result)
    }
}

extension ShareAction: @preconcurrency NSSharingServicePickerDelegate {
    public func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        if service == nil {
            log.info("Share dismissed")
            finish(.stay)
        }
    }

    public func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, delegateFor sharingService: NSSharingService) -> (any NSSharingServiceDelegate)? {
        self
    }
}

extension ShareAction: @preconcurrency NSSharingServiceDelegate {
    public func sharingService(_ sharingService: NSSharingService, didShareItems items: [Any]) {
        log.info("Shared")
        finish(.close)
    }

    public func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: any Error) {
        log.info("Share failed or cancelled")
        finish(.stay)
    }

    public func sharingService(_ sharingService: NSSharingService, sourceWindowForShareItems items: [Any], sharingContentScope: UnsafeMutablePointer<NSSharingService.SharingContentScope>) -> NSWindow? {
        window
    }
}

import Annotation
import AppKit
import ToolAPI

@MainActor
final class CanvasView: NSView {
    private let image: CGImage
    private let model: EditorModel

    init(frame: CGRect, image: CGImage, model: EditorModel) {
        self.image = image
        self.model = model
        super.init(frame: frame)
        wantsLayer = true
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.35
        layer?.shadowRadius = 15
        layer?.shadowOffset = CGSize(width: 0, height: -10)
        layer?.masksToBounds = false
            }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool { false }
    override var acceptsFirstResponder: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() {
        let cursor: NSCursor = model.isSelectingText ? .iBeam : .crosshair
        addCursorRect(bounds, cursor: cursor)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.interpolationQuality = .high
        context.draw(image, in: bounds)
        context.saveGState()
        context.translateBy(x: 0, y: bounds.height)
        context.scaleBy(x: bounds.width / CGFloat(image.width), y: -bounds.height / CGFloat(image.height))
        Renderer.draw(model.annotationsToDraw, in: context, imageSize: CGSize(width: image.width, height: image.height), source: image)
        context.restoreGState()
    }

    override func mouseDown(with event: NSEvent) {
        guard !model.isSelectingText else { return }
        model.beginDraft(at: pixel(for: event), modifiers: modifiers(event))
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        model.moveDraft(to: pixel(for: event), modifiers: modifiers(event))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        model.endDraft(at: pixel(for: event), modifiers: modifiers(event))
        needsDisplay = true
    }

    override func flagsChanged(with event: NSEvent) {
        guard model.draft != nil, let location = window?.mouseLocationOutsideOfEventStream else { return super.flagsChanged(with: event) }
        let point = EditorGeometry.imagePixel(for: convert(location, from: nil), viewSize: bounds.size, imagePixels: CGSize(width: image.width, height: image.height))
        model.moveDraft(to: point, modifiers: modifiers(event))
        needsDisplay = true
    }

    private func pixel(for event: NSEvent) -> CGPoint {
        let point = convert(event.locationInWindow, from: nil)
        return EditorGeometry.imagePixel(for: point, viewSize: bounds.size, imagePixels: CGSize(width: image.width, height: image.height))
    }

    private func modifiers(_ event: NSEvent) -> ToolModifiers {
        event.modifierFlags.contains(.shift) ? .shift : []
    }
}

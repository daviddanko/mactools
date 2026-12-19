import AppKit
import QuartzCore

final class OverlayView: NSView {
    static let hintString = "Drag to capture  ·  Hold ⌥ to copy text  ·  Esc cancels"

    /// The selection, and whether ⌥ was held to copy its text.
    var onSelect: (@MainActor (CGRect, Bool) -> Void)?
    var onCancel: (@MainActor () -> Void)?

    private let root = CALayer()
    private let base = CALayer()
    private let backdrop = CALayer()
    private let hole = CALayer()
    private let holeMask = CAShapeLayer()
    private let border = CAShapeLayer()
    private let hint = CALayer()
    private let hintText = CATextLayer()
    private let flashLayer = CALayer()
    private var start: CGPoint?
    private var end: CGPoint?
    private var selection: CGRect = .zero
    private var locked = false
    /// ⌥ is held: the selection copies text, and its border is dashed; the
    /// screen loses its blur, to read the text, and the pointer is an I-beam.
    private var textMode = false {
        didSet {
            guard textMode != oldValue else { return }
            setBlurred(!textMode)
            window?.invalidateCursorRects(for: self)
            claimCursor()
        }
    }

    init(frame: CGRect, sharp: CGImage, backdropImage: CGImage, contentsScale: CGFloat) {
        super.init(frame: frame)
        layer = root
        wantsLayer = true
        root.frame = bounds
        for sublayer in [base, backdrop, hole] {
            sublayer.frame = bounds
            sublayer.contentsGravity = .resize
            root.addSublayer(sublayer)
        }
        base.contents = sharp
        backdrop.contents = backdropImage
        backdrop.opacity = 0
        hole.contents = sharp
        holeMask.frame = bounds
        hole.mask = holeMask

        border.fillColor = nil
        border.strokeColor = NSColor.white.withAlphaComponent(0.92).cgColor
        border.lineWidth = 1
        root.addSublayer(border)

        let hintFont = NSFont.systemFont(ofSize: 13, weight: .medium)
        let hintSize = (Self.hintString as NSString).size(withAttributes: [.font: hintFont])
        hint.frame = CGRect(x: bounds.midX - hintSize.width / 2 - 18, y: bounds.maxY - 100, width: hintSize.width + 36, height: hintSize.height + 18)
        hint.backgroundColor = NSColor.black.withAlphaComponent(0.45).cgColor
        hint.cornerRadius = hint.frame.height / 2
        hint.opacity = 0
        hintText.string = Self.hintString
        hintText.font = hintFont
        hintText.fontSize = 13
        hintText.foregroundColor = NSColor.white.cgColor
        hintText.alignmentMode = .center
        hintText.contentsScale = contentsScale
        hintText.frame = CGRect(x: 0, y: 8, width: hint.frame.width, height: hintSize.height + 2)
        hint.addSublayer(hintText)
        root.addSublayer(hint)

        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseMoved, .cursorUpdate, .inVisibleRect], owner: self))

        flashLayer.backgroundColor = NSColor.white.cgColor
        flashLayer.opacity = 0
        root.addSublayer(flashLayer)
    }

    func flash(_ rect: CGRect) {
        locked = true
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        flashLayer.frame = rect
        CATransaction.commit()
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.85
        fade.toValue = 0
        fade.duration = 0.2
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        flashLayer.add(fade, forKey: "flash")
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func fadeIn(duration: CFTimeInterval) {
        for sublayer in textMode ? [hint] : [backdrop, hint] {
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0
            fade.toValue = 1
            fade.duration = duration
            fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
            sublayer.add(fade, forKey: "fade")
            sublayer.opacity = 1
        }
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: cursor) }

    private var cursor: NSCursor { textMode ? .iBeam : .crosshair }

    func claimCursor() {
        cursor.set()
    }

    /// Fades the blurred copy of the screen in or out.
    private func setBlurred(_ blurred: Bool) {
        let target: Float = blurred ? 1 : 0
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = backdrop.presentation()?.opacity ?? backdrop.opacity
        fade.toValue = target
        fade.duration = 0.15
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
        backdrop.add(fade, forKey: "fade")
        backdrop.opacity = target
    }

    override func cursorUpdate(with event: NSEvent) {
        claimCursor()
    }

    override func mouseMoved(with event: NSEvent) {
        claimCursor()
    }

    override func mouseDown(with event: NSEvent) {
        claimCursor()
        guard !locked else { return }
        start = convert(event.locationInWindow, from: nil)
        end = start
        textMode = event.modifierFlags.contains(.option)
        reshape()
    }

    override func mouseDragged(with event: NSEvent) {
        claimCursor()
        guard !locked, start != nil else { return }
        end = convert(event.locationInWindow, from: nil)
        reshape()
    }

    override func mouseUp(with event: NSEvent) {
        guard !locked, start != nil else { return }
        start = nil
        end = nil
        guard SelectionGeometry.isUsable(selection) else {
            selection = .zero
            update()
            return
        }
        onSelect?(selection, event.modifierFlags.contains(.option))
    }

    override func flagsChanged(with event: NSEvent) {
        let held = event.modifierFlags.contains(.option)
        guard held != textMode, !locked else { return }
        textMode = held
        reshape()
    }

    /// Half the I-beam's height: a text drag reaches this far above and below
    /// the pointer, so aiming at the middle of a line takes the whole line.
    private var textReach: CGFloat { (NSCursor.iBeam.image.size.height / 2).rounded() }

    /// The selection from the drag so far, as a crosshair or an I-beam sees it.
    private func reshape() {
        if let start, let end, start != end {
            selection = textMode
                ? SelectionGeometry.textRect(from: start, to: end, reach: textReach, in: bounds)
                : SelectionGeometry.rect(from: start, to: end, in: bounds)
        } else {
            selection = .zero
        }
        update()
    }

    override func keyDown(with event: NSEvent) {
        guard !locked else { return }
        if event.keyCode == 53 {
            onCancel?()
        } else {
            super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        guard !locked else { return }
        onCancel?()
    }

    private func update() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard selection.width > 0, selection.height > 0 else {
            holeMask.path = nil
            border.path = nil
            hint.isHidden = false
            return
        }
        hint.isHidden = true
        border.lineDashPattern = textMode ? [6, 4] : nil
        holeMask.path = CGPath(rect: selection, transform: nil)
        border.path = CGPath(rect: selection.insetBy(dx: 0.5, dy: 0.5), transform: nil)
    }
}

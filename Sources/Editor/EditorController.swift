import ActionAPI
import Annotation
import AppKit
import MacToolsCore
import SwiftUI
import ToolAPI

public enum EditorOutcome: Sendable, Equatable {
    case copied
    case shared
    case saved
    case discarded
}

@MainActor
public final class EditorController {
    private let image: CGImage
    private let window: EditorWindow
    private let canvas: CanvasView
    private let model: EditorModel
    private let runner: EditorActionRunner
    private let onClose: @MainActor (EditorOutcome) -> Void
    private let onPreferencesChanged: @MainActor (EditorPreferences) -> Void
    private let tips = TipController()
    private let liveText: LiveTextController
    private let log = Log.logger("editor")
    private let openedAt = Date()
    private var closed = false
    private var preferencesWatcher: PreferencesWatcher?
    public var othersOpen: @MainActor () -> Bool = { false }

    public init(
        image: CGImage,
        pixelsPerPoint: CGFloat,
        visibleFrame: CGRect,
        tools: ToolRegistry,
        actions: EditorActions,
        preferences: EditorPreferences,
        onPreferencesChanged: @escaping @MainActor (EditorPreferences) -> Void,
        onClose: @escaping @MainActor (EditorOutcome) -> Void
    ) {
        self.image = image
        self.runner = EditorActionRunner(actions: actions)
        self.onClose = onClose
        self.onPreferencesChanged = onPreferencesChanged
        let scale = pixelsPerPoint > 0 ? pixelsPerPoint : 1
        let points = CGSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
        let layout = EditorGeometry.layout(imagePoints: points, visibleFrame: visibleFrame)
        let model = EditorModel(tools: tools, pixelsPerPoint: scale, preferences: preferences)
        let window = EditorWindow(frame: layout.windowFrame)
        let canvas = CanvasView(frame: layout.imageRect, image: image, model: model)

        let size = layout.windowFrame.size
        let glass = NSGlassEffectView(frame: CGRect(origin: .zero, size: size))
        glass.cornerRadius = 28
        let content = NSView(frame: glass.bounds)
        let toolbar = NSHostingView(rootView: ToolbarView(model: model))
        toolbar.frame = CGRect(x: 0, y: size.height - EditorGeometry.toolbarHeight, width: size.width, height: EditorGeometry.toolbarHeight)
        toolbar.sizingOptions = []
        content.addSubview(toolbar)
        content.addSubview(canvas)
        glass.contentView = content
        let shape = NSView(frame: glass.bounds)
        shape.wantsLayer = true
        shape.layer?.cornerRadius = 28
        shape.layer?.cornerCurve = .continuous
        shape.layer?.masksToBounds = true
        shape.addSubview(glass)
        window.contentView = shape

        self.model = model
        self.window = window
        self.canvas = canvas
        self.liveText = LiveTextController(canvas: canvas)
        model.onCommand = { [weak self] command in
            _ = self?.handle(command)
        }
        window.onCommand = { [weak self] command in
            self?.handle(command) ?? false
        }
        model.onToolbarInteraction = { [weak self] in
            self?.focusCanvas()
        }
        model.scheduleTip = { [weak model] id in
            _ = Task { @MainActor in
                try? await Task.sleep(for: EditorModel.tipDelay)
                model?.tipDue(id)
            }
        }
        model.onTipChanged = { [weak self] tip in
            self?.tipChanged(tip)
        }
        model.onSelectTextChanged = { [weak self] in
            self?.selectTextChanged()
        }
        model.onDocumentChanged = { [weak self] in
            self?.refreshLiveText()
        }
        window.onOptionChanged = { [weak self] held in
            guard let self else { return }
            self.model.setOptionHeld(held, keepSelecting: self.liveText.hasTextSelection)
        }
        preferencesWatcher = PreferencesWatcher(read: { [weak model] in model?.preferences ?? preferences }, save: onPreferencesChanged)
        window.onResignKey = { [weak self] in
            guard let self else { return }
            self.model.lostFocus(keepSelecting: self.liveText.hasTextSelection)
        }
    }

    public func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(canvas)
        log.info("Editor opened at \(Int(self.window.frame.width), privacy: .public)×\(Int(self.window.frame.height), privacy: .public) pt")
    }

    public func close(_ outcome: EditorOutcome) {
        guard !closed else { return }
        closed = true
        model.hideTip()
        tips.hide()
        liveText.cancel()
        runner.cancelAll()
        window.orderOut(nil)
        let window = self.window
        Task { @MainActor in
            window.contentView = nil
            window.close()
        }
        if !othersOpen() {
            NSApp.hide(nil)
        }
        log.info("Editor closed: \(String(describing: outcome), privacy: .public), \(self.model.document.items.count, privacy: .public) marks, open \(Int(Date().timeIntervalSince(self.openedAt)), privacy: .public) s")
        preferencesWatcher?.stop()
        onPreferencesChanged(model.preferences)
        let onClose = self.onClose
        Task { @MainActor in
            onClose(outcome)
        }
    }

    @discardableResult
    private func handle(_ command: EditorCommand) -> Bool {
        guard !closed, EditorWindow.routesCommands(sheet: window.attachedSheet) else { return false }
        switch command {
        case .copy:
            if model.copyTarget(hasTextSelection: liveText.hasTextSelection) == .text {
                copySelectedText()
            } else {
                run(command)
            }
        case .share, .save:
            run(command)
        case .close:
            close(.discarded)
        case .undo:
            model.document.undo()
            canvas.needsDisplay = true
            refreshLiveText()
        case .redo:
            model.document.redo()
            canvas.needsDisplay = true
            refreshLiveText()
        case .escape:
            if model.selectTextToggle {
                model.leaveSelectText()
                return true
            }
            return handle(.close)
        case .selectTool(let key):
            guard let tool = model.tools.tool(forKey: key) else { return true }
            model.selectTool(tool.descriptor.id)
            window.invalidateCursorRects(for: canvas)
        case .ignore:
            break
        }
        return true
    }

    private func selectTextChanged() {
        guard !closed else { return }
        refreshLiveText()
        if !model.isSelectingText {
            window.makeFirstResponder(canvas)
        }
        window.invalidateCursorRects(for: canvas)
        canvas.needsDisplay = true
    }

    private func refreshLiveText() {
        guard !closed else { return }
        let image = self.image
        let model = self.model
        liveText.update(model: model) { [weak model] in
            guard let model else { return nil }
            return Renderer.flatten(image, annotations: model.document.items)
        }
    }

    private func copySelectedText() {
        let text = liveText.selectedText
        guard !text.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        log.info("Copied text")
    }

    private func tipChanged(_ tip: ToolbarTip?) {
        guard !closed, let tip, window.isKeyWindow else {
            tips.hide()
            return
        }
        tips.show(tip, below: window, toolbarHeight: EditorGeometry.toolbarHeight)
    }

    private func focusCanvas() {
        guard !closed else { return }
        window.makeFirstResponder(canvas)
        window.invalidateCursorRects(for: canvas)
    }

    private func run(_ command: EditorCommand) {
        guard let entry = runner.action(for: command), runner.begin(entry.0.id) else { return }
        let (action, outcome) = entry
        guard let flattened = Renderer.flatten(image, annotations: model.document.items) else {
            log.error("Flatten failed; the editor stays open")
            runner.end(action.id)
            return
        }
        let context = ActionContext(window: window, anchor: model.shareAnchor, pixelsPerPoint: model.style.pixelsPerPoint)
        Task { @MainActor [weak self] in
            let result = await action.perform(image: flattened, context: context)
            guard let self else { return }
            self.runner.end(action.id)
            if result == .close, !self.closed {
                self.close(outcome)
            }
        }
    }
}

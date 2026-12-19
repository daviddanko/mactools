import AppKit
import CaptureAPI
import MacToolsCore
import Editor
import Imaging
import Output
import Overlay
import PreviewAPI
import ToolAPI

@MainActor
final class CaptureFlow {
    static let messageSeconds: TimeInterval = 8

    private let capturer: any ScreenCapturer
    private let presenter: any PreviewPresenter
    private let tools: ToolRegistry
    private let settings: @MainActor () -> AppSettings
    private let openSettings: @MainActor () -> Void
    private let editorSlot: SettingsSlot
    private let log = Log.logger("flow")
    private var session = CaptureSession()
    private var frame: Frame?
    private var selection: CGRect?
    private var capture: CGImage?
    private var capturePixelsPerPoint: CGFloat = 1
    private var captureDisplayID: CGDirectDisplayID?
    private var editor: EditorController?
    private var overlay: OverlayController?
    private var failure: CaptureError?
    private var messageShown = false
    private var pressedAt = Date()

    init(
        capturer: any ScreenCapturer,
        presenter: any PreviewPresenter,
        tools: ToolRegistry,
        settings: @escaping @MainActor () -> AppSettings,
        editorSlot: SettingsSlot,
        openSettings: @escaping @MainActor () -> Void
    ) {
        self.capturer = capturer
        self.presenter = presenter
        self.tools = tools
        self.settings = settings
        self.openSettings = openSettings
        self.editorSlot = editorSlot
    }

    var othersOpen: @MainActor () -> Bool = { false }

    var isEditorOpen: Bool {
        editor != nil
    }

    func shortcutPressed() {
        if session.phase == .editing, let editor {
            NSApp.unhide(nil)
            editor.show()
            return
        }
        if session.phase == .idle || session.phase == .previewing {
            pressedAt = Date()
        }
        send(.shortcut)
    }

    private func send(_ event: CaptureEvent) {
        let before = session.phase
        let commands = session.handle(event)
        if session.phase != before {
            log.debug("Phase \(String(describing: before), privacy: .public) → \(String(describing: self.session.phase), privacy: .public) on \(String(describing: event), privacy: .public)")
        } else if commands.isEmpty {
            log.debug("Ignored \(String(describing: event), privacy: .public) while \(String(describing: before), privacy: .public)")
        }
        for command in commands {
            run(command)
        }
        if session.phase == .idle {
            capture = nil
        }
    }

    private func run(_ command: CaptureCommand) {
        switch command {
        case .startCapture:
            startCapture()
        case .showOverlay:
            showOverlay()
        case .closeOverlay:
            overlay?.close()
            overlay = nil
            if selection == nil {
                frame = nil
            }
        case .copyAndPreview:
            copyAndPreview()
        case .dismissPreview:
            presenter.dismiss()
            capture = nil
        case .openEditor:
            openEditor()
        case .reportFailure:
            if let failure {
                report(failure)
            }
            failure = nil
        }
    }

    private func startCapture() {
        if messageShown {
            presenter.dismiss()
            messageShown = false
        }
        if NSApp.isHidden {
            NSApp.unhideWithoutActivation()
        }
        let point = NSEvent.mouseLocation
        Task { [weak self] in
            guard let self else { return }
            do {
                self.frame = try await self.capturer.captureDisplay(containing: point)
                self.send(.frameReady)
            } catch {
                self.failure = (error as? CaptureError) ?? .failed(error.localizedDescription)
                self.log.error("Capture failed: \(String(describing: self.failure), privacy: .public)")
                self.send(.captureFailed)
            }
        }
    }

    private func showOverlay() {
        guard let frame else {
            send(.selectionCancelled)
            return
        }
        let current = settings().clamped()
        let overlay = OverlayController(frame: frame, strength: current.frost) { [weak self] result in
            guard let self else { return }
            switch result {
            case .cancelled:
                self.send(.selectionCancelled)
            case .selected(let rect):
                self.selection = rect
                self.send(.selectionMade)
            case .text(let rect):
                let image = Crop.image(frame, selection: rect)
                self.send(.selectionCancelled)
                if let image { self.copyText(in: image, on: frame) }
            }
        }
        self.overlay = overlay
        overlay.show()
        log.info("Shortcut to overlay in \(Self.milliseconds(since: self.pressedAt), privacy: .public) ms")
    }

    private func copyAndPreview() {
        let frame = self.frame
        let selection = self.selection
        self.frame = nil
        self.selection = nil
        guard let frame, let selection, let image = Crop.image(frame, selection: selection) else {
            log.error("Nothing to copy: the selection is outside the captured frame")
            send(.previewDismissed)
            return
        }
        let started = Date()
        guard let png = ImageEncoder.png(image) else {
            log.error("PNG encoding failed")
            send(.previewDismissed)
            return
        }
        let ok = PasteboardWriter.copy(png: png)
        log.info("Copied \(image.width, privacy: .public)×\(image.height, privacy: .public) px, \(png.count / 1024, privacy: .public) KB in \(Self.milliseconds(since: started), privacy: .public) ms, ok \(ok, privacy: .public)")
        guard let screen = ScreenInfo(displayID: frame.displayID) ?? ScreenInfo.containing(NSEvent.mouseLocation) else {
            send(.previewDismissed)
            return
        }
        capture = image
        capturePixelsPerPoint = frame.pixelsPerPoint
        captureDisplayID = frame.displayID
        presenter.present(
            .copied(thumbnail: image, from: frame.globalRect(selection)),
            seconds: TimeInterval(settings().clamped().previewSeconds),
            on: screen,
            open: { [weak self] in self?.send(.previewOpened) },
            dismissed: { [weak self] in self?.send(.previewTimedOut) }
        )
    }

    /// ⌥ held while selecting: reads the area's text and copies it, with a
    /// word from the notch either way.
    private func copyText(in image: CGImage, on frame: Frame) {
        let started = Date()
        Task { [weak self] in
            let text = await Task.detached(priority: .userInitiated) { TextRecognizer.text(in: image) }.value
            guard let self else { return }
            let lines = text.split(whereSeparator: \.isNewline).count
            self.log.info("Text from screen: \(lines, privacy: .public) lines in \(Self.milliseconds(since: started), privacy: .public) ms")
            if lines > 0 {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
            guard let screen = ScreenInfo(displayID: frame.displayID) ?? ScreenInfo.containing(NSEvent.mouseLocation) else { return }
            let first = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            let content: PreviewContent = lines == 0
                ? .message(title: "No text found", detail: "Nothing was copied", actionTitle: nil)
                : .message(title: lines == 1 ? "Copied text" : "Copied \(lines) lines of text", detail: String(first.prefix(60)), actionTitle: nil)
            self.messageShown = true
            self.presenter.present(
                content,
                seconds: TimeInterval(self.settings().clamped().previewSeconds),
                on: screen,
                open: { [weak self] in self?.messageShown = false },
                dismissed: { [weak self] in self?.messageShown = false }
            )
        }
    }

    private func openEditor() {
        guard let capture else {
            send(.editorClosed)
            return
        }
        let screen = NSScreen.screens.first { $0.displayID == captureDisplayID } ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame else {
            send(.editorClosed)
            return
        }
        let editor = EditorController(
            image: capture,
            pixelsPerPoint: capturePixelsPerPoint,
            visibleFrame: visibleFrame,
            tools: tools,
            actions: EditorActions(copy: CopyAction(), save: SaveAction()),
            preferences: editorSlot.load(EditorPreferences.self),
            onPreferencesChanged: { [editorSlot] preferences in
                editorSlot.save(preferences)
            }
        ) { [weak self] _ in
            guard let self else { return }
            self.editor = nil
            self.capture = nil
            self.send(.editorClosed)
        }
        editor.othersOpen = othersOpen
        self.editor = editor
        editor.show()
    }

    private func report(_ error: CaptureError) {
        let content: PreviewContent
        switch error {
        case .permissionRequested:
            log.notice("Screen Recording requested from macOS")
            return
        case .permissionDenied:
            content = .message(title: "MacTools needs Screen Recording", detail: "Allow it in System Settings, then reopen MacTools", actionTitle: "Open Settings")
        case .displayNotFound:
            content = .message(title: "Couldn't capture the screen", detail: "The display wasn't found", actionTitle: nil)
        case .failed:
            content = .message(title: "Couldn't capture the screen", detail: "Something went wrong. Try again.", actionTitle: nil)
        }
        guard let screen = ScreenInfo.containing(NSEvent.mouseLocation) else { return }
        messageShown = true
        presenter.present(
            content,
            seconds: Self.messageSeconds,
            on: screen,
            open: { [weak self] in
                self?.messageShown = false
                self?.openSettings()
            },
            dismissed: { [weak self] in self?.messageShown = false }
        )
    }

    private static func milliseconds(since date: Date) -> Int {
        Int(Date().timeIntervalSince(date) * 1000)
    }
}

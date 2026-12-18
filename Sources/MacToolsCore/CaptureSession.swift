public enum CapturePhase: Equatable, Sendable {
    case idle, capturing, selecting, previewing, editing
}

public enum CaptureEvent: Equatable, Sendable {
    case shortcut, frameReady, captureFailed, selectionCancelled, selectionMade, previewTimedOut, previewDismissed, previewOpened, editorClosed
}

public enum CaptureCommand: Equatable, Sendable {
    case startCapture, showOverlay, closeOverlay, copyAndPreview, dismissPreview, openEditor, reportFailure
}

public struct CaptureSession: Sendable {
    public private(set) var phase: CapturePhase = .idle

    public init() {}

    public mutating func handle(_ event: CaptureEvent) -> [CaptureCommand] {
        switch (phase, event) {
        case (.idle, .shortcut):
            phase = .capturing
            return [.startCapture]
        case (.capturing, .frameReady):
            phase = .selecting
            return [.showOverlay]
        case (.capturing, .captureFailed):
            phase = .idle
            return [.reportFailure]
        case (.selecting, .selectionCancelled):
            phase = .idle
            return [.closeOverlay]
        case (.selecting, .selectionMade):
            phase = .previewing
            return [.closeOverlay, .copyAndPreview]
        case (.previewing, .shortcut):
            phase = .capturing
            return [.dismissPreview, .startCapture]
        case (.previewing, .previewTimedOut), (.previewing, .previewDismissed):
            phase = .idle
            return []
        case (.previewing, .previewOpened):
            phase = .editing
            return [.openEditor]
        case (.editing, .editorClosed):
            phase = .idle
            return []
        default:
            return []
        }
    }
}

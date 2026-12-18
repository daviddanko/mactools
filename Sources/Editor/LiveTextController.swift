import AppKit
import MacToolsCore
import VisionKit

@MainActor
final class LiveTextController: NSObject, ImageAnalysisOverlayViewDelegate {
    private let overlay = ImageAnalysisOverlayView()
    private var task: Task<Void, Never>?
    private var shownRevision: Int?
    private weak var model: EditorModel?
    private let log = Log.logger("livetext")

    init(canvas: CanvasView) {
        super.init()
        overlay.frame = canvas.frame
        overlay.delegate = self
        overlay.isSupplementaryInterfaceHidden = true
        overlay.preferredInteractionTypes = []
        canvas.superview?.addSubview(overlay, positioned: .above, relativeTo: canvas)
    }

    var hasTextSelection: Bool {
        guard let model, shownRevision == model.document.revision else { return false }
        return overlay.hasActiveTextSelection
    }

    var selectedText: String {
        overlay.selectedText
    }

    func update(model: EditorModel, flatten: @escaping @MainActor () -> CGImage?) {
        self.model = model
        if shownRevision != model.document.revision {
            overlay.analysis = nil
            shownRevision = nil
        }
        if !model.isSelectingText {
            overlay.resetSelection()
        }
        overlay.preferredInteractionTypes = model.isSelectingText ? .textSelection : []
        guard model.needsAnalysis else { return }
        let revision = model.document.revision
        model.analysisStarted(revision: revision)
        guard let image = flatten() else {
            model.analysisFailed()
            return
        }
        task?.cancel()
        let started = Date()
        task = Task { [weak self, weak model] in
            do {
                let analysis = try await ImageAnalyzer().analyze(image, orientation: .up, configuration: ImageAnalyzer.Configuration([.text]))
                guard !Task.isCancelled, let self, let model else { return }
                let hasText = analysis.hasResults(for: .text)
                let ms = Int(Date().timeIntervalSince(started) * 1000)
                self.log.info("Text analysis: \(ms, privacy: .public) ms, text found: \(hasText, privacy: .public)")
                if revision == model.document.revision {
                    self.overlay.analysis = analysis
                    self.shownRevision = revision
                }
                model.analysisFinished(revision: revision, hasText: hasText)
                self.update(model: model, flatten: flatten)
            } catch {
                guard !Task.isCancelled, let model else { return }
                self?.log.error("Text analysis failed")
                model.analysisFailed()
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        overlay.preferredInteractionTypes = []
        overlay.analysis = nil
        shownRevision = nil
    }

    nonisolated func contentsRect(for overlayView: ImageAnalysisOverlayView) -> CGRect {
        CGRect(x: 0, y: 0, width: 1, height: 1)
    }
}

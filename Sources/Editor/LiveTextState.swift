import Foundation

enum LiveTextPhase: Equatable {
    case idle
    case analysing
    case ready(hasText: Bool)
    case failed
}

enum CopyTarget: Equatable {
    case image
    case text
}

extension EditorModel {
    var isSelectingText: Bool {
        (selectTextToggle || optionHeld) && draft == nil
    }

    var needsAnalysis: Bool {
        isSelectingText && analysedRevision != document.revision && liveTextPhase != .analysing
    }

    func toggleSelectText() {
        selectTextToggle.toggle()
        selectTextMayHaveChanged()
    }

    func setOptionHeld(_ held: Bool, keepSelecting: Bool = false) {
        if held, draft != nil {
            return
        }
        guard optionHeld != held else { return }
        if !held, keepSelecting, isSelectingText {
            selectTextToggle = true
        }
        optionHeld = held
        selectTextMayHaveChanged()
    }

    func lostFocus(keepSelecting: Bool) {
        setOptionHeld(false, keepSelecting: keepSelecting)
    }

    func leaveSelectText() {
        guard selectTextToggle else { return }
        selectTextToggle = false
        selectTextMayHaveChanged()
    }

    func analysisStarted(revision: Int) {
        liveTextPhase = .analysing
    }

    func analysisFinished(revision: Int, hasText: Bool) {
        guard revision == document.revision else {
            liveTextPhase = .idle
            return
        }
        analysedRevision = revision
        liveTextPhase = .ready(hasText: hasText)
    }

    func analysisFailed() {
        liveTextPhase = .failed
    }

    func copyTarget(hasTextSelection: Bool) -> CopyTarget {
        isSelectingText && hasTextSelection ? .text : .image
    }

    func selectTextMayHaveChanged() {
        let selecting = isSelectingText
        guard selecting != wasSelectingText else { return }
        wasSelectingText = selecting
        onSelectTextChanged?()
    }
}

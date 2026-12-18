import Annotation
import MacToolsCore
import CoreGraphics
import Testing
import ToolAPI
import StandardTools
@testable import Editor

@MainActor
final class SelectTextRecorder {
    var changes = 0
}

@MainActor
@Suite struct LiveTextModelTests {
    let registry = try! ToolRegistry([BrushTool(), ArrowTool(), RectangleTool(), RedactTool()])

    func model() -> EditorModel {
        let m = EditorModel(tools: registry, pixelsPerPoint: 1, preferences: .defaults)
        m.selectTool(BrushTool.descriptor.id)
        return m
    }

    func stroke() -> Stroke {
        Stroke(points: [.zero, CGPoint(x: 10, y: 10)], color: Style.red, width: 1)
    }

    @Test func toggleEntersAndLeaves() {
        let m = model()
        let recorder = SelectTextRecorder()
        m.onSelectTextChanged = { recorder.changes += 1 }
        m.toggleSelectText()
        #expect(m.isSelectingText)
        #expect(recorder.changes == 1)
        m.toggleSelectText()
        #expect(!m.isSelectingText)
        #expect(recorder.changes == 2)
    }

    @Test func optionHoldsTheModeWhileDown() {
        let m = model()
        m.setOptionHeld(true)
        #expect(m.isSelectingText)
        m.setOptionHeld(false)
        #expect(!m.isSelectingText)
    }

    @Test func releasingOptionWithASelectionKeepsTheMode() {
        let m = model()
        m.setOptionHeld(true)
        m.setOptionHeld(false, keepSelecting: true)
        #expect(m.selectTextToggle)
        #expect(m.isSelectingText)
        m.setOptionHeld(true)
        m.setOptionHeld(false, keepSelecting: true)
        #expect(m.isSelectingText)
        let plain = model()
        plain.setOptionHeld(false, keepSelecting: true)
        #expect(!plain.selectTextToggle)
    }

    @Test func optionIsIgnoredWhileDrawing() {
        let m = model()
        m.beginDraft(at: .zero, modifiers: [])
        m.setOptionHeld(true)
        #expect(!m.optionHeld)
        #expect(m.draft != nil)
        #expect(!m.isSelectingText)
    }

    @Test func drawingIsBlockedWhileSelecting() {
        let m = model()
        m.toggleSelectText()
        m.beginDraft(at: .zero, modifiers: [])
        #expect(m.draft == nil)
    }

    @Test func choosingAToolLeavesTheMode() {
        let m = model()
        m.toggleSelectText()
        m.selectTool(BrushTool.descriptor.id)
        #expect(!m.selectTextToggle)
        #expect(!m.isSelectingText)
    }

    @Test func analysisUsesTheCurrentRevision() {
        let m = model()
        m.toggleSelectText()
        #expect(m.needsAnalysis)
        m.analysisStarted(revision: 0)
        #expect(m.liveTextPhase == .analysing)
        #expect(!m.needsAnalysis)
        m.document.add(stroke())
        m.analysisFinished(revision: 0, hasText: true)
        #expect(m.liveTextPhase == .idle)
        #expect(m.needsAnalysis)
        m.analysisStarted(revision: 1)
        m.analysisFinished(revision: 1, hasText: true)
        #expect(m.liveTextPhase == .ready(hasText: true))
        #expect(m.analysedRevision == 1)
        #expect(!m.needsAnalysis)
        m.document.undo()
        #expect(m.needsAnalysis)
    }

    @Test func finishedMarksReportTheChange() {
        let m = model()
        let recorder = SelectTextRecorder()
        m.onDocumentChanged = { recorder.changes += 1 }
        m.beginDraft(at: .zero, modifiers: [])
        m.endDraft(at: CGPoint(x: 20, y: 20), modifiers: [])
        #expect(recorder.changes == 1)
    }

    @Test func noAnalysisOutsideTheMode() {
        let m = model()
        #expect(!m.needsAnalysis)
        m.analysisStarted(revision: 0)
        m.analysisFailed()
        #expect(m.liveTextPhase == .failed)
    }

    @Test func copyTargetFollowsTheSelection() {
        let m = model()
        #expect(m.copyTarget(hasTextSelection: true) == .image)
        #expect(m.copyTarget(hasTextSelection: false) == .image)
        m.toggleSelectText()
        #expect(m.copyTarget(hasTextSelection: true) == .text)
        #expect(m.copyTarget(hasTextSelection: false) == .image)
    }

    @Test func noTextTipSaysSo() {
        #expect(ToolbarTip.selectText(.ready(hasText: false)).detail == "No text found in this screenshot.")
        #expect(ToolbarTip.selectText(.ready(hasText: true)).detail == "Select and copy text in the screenshot. Hold ⌥ to select text for a moment.")
        #expect(ToolbarTip.selectText(.idle).id == "select-text")
        #expect(ToolbarTip.selectText(.idle).title == "Select Text")
        #expect(ToolbarTip.selectText(.idle).keys == "⌥")
    }
}

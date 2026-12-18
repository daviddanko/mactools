import Annotation
import MacToolsCore
import CoreGraphics
import Foundation
import Testing
import ToolAPI
import StandardTools
@testable import Editor

@MainActor
@Suite struct EditorModelTests {
    let registry = try! ToolRegistry([BrushTool(), ArrowTool(), RectangleTool(), RedactTool()])

    func model(_ preferences: EditorPreferences = .defaults) -> EditorModel {
        EditorModel(tools: registry, pixelsPerPoint: 1, preferences: preferences)
    }

    @Test func toolKeyMidDragKeepsTheDraftTool() {
        let m = model()
        m.selectTool(BrushTool.descriptor.id)
        m.beginDraft(at: .zero, modifiers: [])
        m.selectTool(RectangleTool.descriptor.id)
        m.moveDraft(to: CGPoint(x: 20, y: 0), modifiers: [])
        m.endDraft(at: CGPoint(x: 30, y: 0), modifiers: [])
        #expect(m.document.items.last is Stroke)
        #expect(m.draft == nil)
    }

    @Test func shortDragAddsNothing() {
        let m = model()
        m.selectTool(RectangleTool.descriptor.id)
        m.beginDraft(at: .zero, modifiers: [])
        m.endDraft(at: CGPoint(x: 2, y: 0), modifiers: [])
        #expect(m.document.items.isEmpty)
        #expect(!m.canUndo)
    }

    @Test func shapeDragAddsAShape() {
        let m = model()
        m.selectTool(ArrowTool.descriptor.id)
        m.beginDraft(at: .zero, modifiers: [])
        m.moveDraft(to: CGPoint(x: 20, y: 5), modifiers: [])
        m.endDraft(at: CGPoint(x: 40, y: 10), modifiers: [.shift])
        let shape = m.document.items.last as? Shape
        #expect(shape?.kind == .arrow && shape?.constrained == true)
    }

    @Test func marksAreRedAndTwoAndAHalfPointsWide() throws {
        let m = model()
        m.selectTool(RectangleTool.descriptor.id)
        m.beginDraft(at: .zero, modifiers: [])
        m.endDraft(at: CGPoint(x: 40, y: 20), modifiers: [])
        let shape = try #require(m.document.items.last as? Shape)
        #expect(shape.color == Style.red)
        #expect(shape.width == 2.5)
    }

    @Test func preferencesKeepTheTool() {
        let m = model()
        m.selectTool(ArrowTool.descriptor.id)
        #expect(m.preferences == EditorPreferences(toolID: "arrow"))
        #expect(model(m.preferences).currentTool == ArrowTool.descriptor.id)
    }

    @Test func unknownPreferenceToolFallsBackToThePen() {
        #expect(model(EditorPreferences(toolID: "text")).currentTool == BrushTool.descriptor.id)
    }

    @Test func toolbarIsFixed() {
        #expect(ToolbarLayout.items(registry) == [
            .tool(BrushTool.descriptor.id), .tool(ArrowTool.descriptor.id), .tool(RectangleTool.descriptor.id), .tool(RedactTool.descriptor.id),
            .control(.selectText), .divider(1), .control(.undo), .control(.redo), .space,
            .control(.share), .control(.save), .control(.copy),
        ])
    }
}

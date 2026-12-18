import CoreGraphics
import Testing
@testable import Annotation

@Suite struct DocumentTests {
    @Test func addUndoRedo() {
        var d = Document()
        d.add(Stroke(points: [.zero], color: Style.red, width: 1))
        d.add(Stroke(points: [.zero], color: StyleColor(hex: 0x4A90E2), width: 1))
        d.undo()
        #expect(d.items.count == 1 && d.canRedo && d.canUndo)
        d.redo()
        #expect(d.items.count == 2 && !d.canRedo)
    }

    @Test func newStrokeClearsRedo() {
        var d = Document()
        d.add(Stroke(points: [.zero], color: Style.red, width: 1))
        d.undo()
        d.add(Stroke(points: [.zero], color: StyleColor(hex: 0x4A90E2), width: 1))
        #expect(!d.canRedo && d.items.count == 1)
    }

    @Test func undoOnEmptyIsNoOp() {
        var d = Document()
        d.undo()
        d.redo()
        #expect(d.items.isEmpty && !d.canUndo && !d.canRedo)
    }

    @Test func revisionCountsChanges() {
        var d = Document()
        d.undo()
        d.redo()
        #expect(d.revision == 0)
        d.add(Stroke(points: [.zero], color: Style.red, width: 1))
        #expect(d.revision == 1)
        d.undo()
        #expect(d.revision == 2)
        d.redo()
        #expect(d.revision == 3)
        d.redo()
        #expect(d.revision == 3)
    }

    @Test func everyMarkIsTwoAndAHalfPointsOfRed() {
        #expect(Style(pixelsPerPoint: 2).lineWidth == 5)
        #expect(Style(pixelsPerPoint: 1).lineWidth == 2.5)
        #expect(Style(pixelsPerPoint: 1).color == StyleColor(hex: 0xFF2A1F))
    }
}

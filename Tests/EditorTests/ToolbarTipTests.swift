import Foundation
import SwiftUI
import Testing
import ToolAPI
import StandardTools
@testable import Editor

@MainActor
final class TestClock {
    var now = Date(timeIntervalSince1970: 1_000)
}

@MainActor
final class TipRecorder {
    var scheduled: [String] = []
    var reported: [ToolbarTip?] = []
}

@MainActor
@Suite struct ToolbarTipTests {
    let registry = try! ToolRegistry([BrushTool(), ArrowTool(), RectangleTool(), RedactTool()])
    let a = ToolbarTip(id: "undo", title: "Undo", keys: "⌘Z", detail: nil)
    let b = ToolbarTip(id: "redo", title: "Redo", keys: "⇧⌘Z", detail: nil)

    func model(_ clock: TestClock = TestClock()) -> EditorModel {
        EditorModel(tools: registry, pixelsPerPoint: 1, now: { MainActor.assumeIsolated { clock.now } })
    }

    @Test func selectionIsAFixedBlueThatHoverDeepens() {
        #expect(Highlight.selectedOpacity(hovered: false) == 0.28)
        #expect(Highlight.selectedOpacity(hovered: true) == 0.36)
        #expect(Highlight.tile(selected: false, open: false, hovered: false) == Color.white.opacity(0))
        #expect(Highlight.tile(selected: true, open: true, hovered: false) == Color(.sRGB, red: 0x0A / 255, green: 0x84 / 255, blue: 1, opacity: 0.28))
    }

    @Test func hoverHighlightsAtOnceAndShowsTheTipOnlyWhenDue() {
        let m = model()
        let recorder = TipRecorder()
        m.scheduleTip = { recorder.scheduled.append($0) }
        m.hoverBegan(a)
        #expect(m.hovered == "undo")
        #expect(m.tip == nil)
        #expect(recorder.scheduled == ["undo"])
        m.tipDue("undo")
        #expect(m.tip == a)
    }

    @Test func leavingHidesTheTipAndClearsTheHighlight() {
        let m = model()
        m.hoverBegan(a)
        m.tipDue("undo")
        m.hoverEnded("undo")
        #expect(m.tip == nil)
        #expect(m.hovered == nil)
    }

    @Test func aStaleTimerShowsNothing() {
        let m = model()
        m.hoverBegan(a)
        m.hoverEnded("undo")
        m.tipDue("undo")
        #expect(m.tip == nil)
        m.hoverBegan(b)
        m.tipDue("undo")
        #expect(m.tip == nil)
    }

    @Test func movingToTheNextControlShowsItsTipAtOnce() {
        let m = model()
        m.hoverBegan(a)
        m.tipDue("undo")
        m.hoverBegan(b)
        #expect(m.tip == b)
        m.hoverEnded("undo")
        #expect(m.tip == b)
        #expect(m.hovered == "redo")
    }

    @Test func tipsStayWarmBrieflyAfterLeaving() {
        let clock = TestClock()
        let m = model(clock)
        m.hoverBegan(a)
        m.tipDue("undo")
        m.hoverEnded("undo")
        clock.now += 0.3
        m.hoverBegan(b)
        #expect(m.tip == b)
        m.hoverEnded("redo")
        clock.now += 1
        m.hoverBegan(a)
        #expect(m.tip == nil)
    }

    @Test func pressingAControlHidesTheTip() {
        let m = model()
        m.hoverBegan(a)
        m.tipDue("undo")
        m.fromToolbar {}
        #expect(m.tip == nil)
        m.hoverBegan(b)
        #expect(m.tip == nil)
    }

    @Test func toolTipsCarryNameKeyAndSummary() {
        let tip = ToolbarTip.tool(BrushTool.descriptor)
        #expect(tip.id == "tool.brush")
        #expect(tip.title == "Pen")
        #expect(tip.keys == "P")
        #expect(tip.detail == BrushTool.descriptor.summary)
    }

    @Test func tipChangesAreReported() {
        let m = model()
        let recorder = TipRecorder()
        m.onTipChanged = { recorder.reported.append($0) }
        m.hoverBegan(a)
        m.tipDue("undo")
        m.hoverEnded("undo")
        #expect(recorder.reported == [a, nil])
    }
}

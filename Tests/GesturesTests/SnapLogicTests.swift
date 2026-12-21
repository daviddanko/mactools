import CoreGraphics
import Testing
@testable import Gestures

@Suite struct SnapLogicTests {
    let visible = CGRect(x: 0, y: 25, width: 1511, height: 957)

    @Test func halvesSplitTheVisibleArea() {
        let left = SnapLogic.half(.left, of: visible)
        let right = SnapLogic.half(.right, of: visible)
        #expect(left == CGRect(x: 0, y: 25, width: 755, height: 957))
        #expect(right == CGRect(x: 755, y: 25, width: 756, height: 957))
    }

    @Test func aFrameNearlyFillingAHalfCounts() {
        let terminal = CGRect(x: 0, y: 25, width: 749, height: 950)
        #expect(SnapLogic.side(of: terminal, in: visible) == .left)
        #expect(SnapLogic.side(of: CGRect(x: 200, y: 100, width: 800, height: 600), in: visible) == nil)
    }

    @Test func movesAsOnWindows() {
        #expect(SnapLogic.move(pressed: .left, snapped: nil, canRestore: false, screen: 0, screens: 1) == .snap(.left, screen: 0))
        #expect(SnapLogic.move(pressed: .right, snapped: .left, canRestore: true, screen: 0, screens: 1) == .restore)
        #expect(SnapLogic.move(pressed: .right, snapped: .left, canRestore: false, screen: 0, screens: 1) == .snap(.right, screen: 0))
        #expect(SnapLogic.move(pressed: .left, snapped: .left, canRestore: true, screen: 0, screens: 1) == .none)
        #expect(SnapLogic.move(pressed: .right, snapped: .right, canRestore: true, screen: 0, screens: 2) == .snap(.left, screen: 1))
        #expect(SnapLogic.move(pressed: .left, snapped: .left, canRestore: true, screen: 1, screens: 2) == .snap(.right, screen: 0))
    }

    @Test func aCarriedWindowIsCentredAndFits() {
        let next = CGRect(x: 1511, y: 0, width: 1920, height: 1055)
        #expect(SnapLogic.centered(CGSize(width: 1000, height: 700), in: next) == CGRect(x: 2011, y: 178, width: 1000, height: 700))
        #expect(SnapLogic.centered(CGSize(width: 3000, height: 700), in: next).width == 1920)
    }

    @Test func findsMacOSTilingItemsByShortcut() {
        #expect(SnapLogic.tileAction(modifiers: 12, key: 123, glyph: nil, char: nil) == .left)
        #expect(SnapLogic.tileAction(modifiers: 12, key: nil, glyph: 0x65, char: nil) == .right)
        #expect(SnapLogic.tileAction(modifiers: 12, key: nil, glyph: nil, char: "\u{F702}") == .left)
        #expect(SnapLogic.tileAction(modifiers: 12, key: nil, glyph: nil, char: "R") == .restore)
        #expect(SnapLogic.tileAction(modifiers: 13, key: 123, glyph: nil, char: nil) == nil)
        #expect(SnapLogic.tileAction(modifiers: 0, key: 123, glyph: nil, char: nil) == nil)
        #expect(SnapLogic.tileAction(modifiers: nil, key: 123, glyph: nil, char: nil) == nil)
    }

    @Test func aDragThatKeepsTheSizeIsAMove() {
        let start = CGRect(x: 0, y: 25, width: 755, height: 957)
        #expect(SnapLogic.isMove(from: start, to: start.offsetBy(dx: 30, dy: 10)))
        #expect(!SnapLogic.isMove(from: start, to: start))
        #expect(!SnapLogic.isMove(from: start, to: CGRect(x: 0, y: 25, width: 700, height: 957)))
    }

    @Test func draggingAwayBringsTheOldSizeBackUnderTheCursor() {
        let dragged = CGRect(x: 40, y: 60, width: 755, height: 957)
        let cursor = CGPoint(x: 40 + 755 / 4, y: 70)
        let back = SnapLogic.unsnapped(CGSize(width: 1000, height: 700), from: dragged, cursor: cursor)
        #expect(back == CGRect(x: (cursor.x - 250).rounded(), y: 60, width: 1000, height: 700))
        #expect(back.minX <= cursor.x && cursor.x <= back.maxX)
    }

    @Test func assistGridKeepsCardsComfortable() {
        let extra = CGSize(width: 12, height: 36)
        let big = CGSize(width: 900, height: 1000)
        #expect(SnapLogic.assistGrid(count: 1, room: big, gap: 12, extra: extra) == (1, 220))
        #expect(SnapLogic.assistGrid(count: 3, room: big, gap: 12, extra: extra) == (3, 220))
        #expect(SnapLogic.assistGrid(count: 4, room: big, gap: 12, extra: extra) == (2, 220))
        #expect(SnapLogic.assistGrid(count: 6, room: big, gap: 12, extra: extra).columns == 3)
        let narrow = SnapLogic.assistGrid(count: 3, room: CGSize(width: 500, height: 1000), gap: 12, extra: extra)
        #expect(narrow.columns == 2 && narrow.width == 220)
        let tiny = SnapLogic.assistGrid(count: 12, room: CGSize(width: 500, height: 400), gap: 12, extra: extra)
        #expect(tiny.width < 180 && tiny.width >= 100)
    }

    @Test func glideEasesOutAndLands() {
        #expect(SnapLogic.easeOut(0) == 0)
        #expect(SnapLogic.easeOut(1) == 1)
        #expect(SnapLogic.easeOut(0.5) > 0.5)
        let a = CGRect(x: 0, y: 0, width: 100, height: 100)
        let b = CGRect(x: 100, y: 50, width: 300, height: 200)
        #expect(SnapLogic.between(a, b, at: 0) == a)
        #expect(SnapLogic.between(a, b, at: 1) == b)
        #expect(SnapLogic.between(a, b, at: 0.5) == CGRect(x: 50, y: 25, width: 200, height: 150))
    }
}

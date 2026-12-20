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

    @Test func columnsKeepCardsLarge() {
        #expect(SnapLogic.columns(count: 1, in: CGSize(width: 700, height: 900)) == 1)
        #expect(SnapLogic.columns(count: 2, in: CGSize(width: 700, height: 900)) == 1)
        #expect(SnapLogic.columns(count: 6, in: CGSize(width: 700, height: 900)) == 2)
        #expect(SnapLogic.columns(count: 3, in: CGSize(width: 1400, height: 400)) == 3)
    }
}

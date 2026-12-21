import Foundation
import Testing
@testable import Clipboard

func text(_ s: String, at seconds: TimeInterval = 0, app: String? = nil) -> ClipItem {
    ClipItem(kind: .text, text: s, digest: "t:" + s, date: Date(timeIntervalSince1970: seconds), app: app)
}

@Suite struct ClipHistoryTests {
    @Test func newestFirst() {
        var h = ClipHistory()
        h.add(text("a", at: 1))
        h.add(text("b", at: 2))
        #expect(h.items.map(\.text) == ["b", "a"])
    }

    @Test func copyingAgainMovesTheOldItemUp() {
        var h = ClipHistory()
        let first = text("a", at: 1)
        h.add(first)
        h.add(text("b", at: 2))
        let again = text("a", at: 3, app: "Notes")
        let dropped = h.add(again)
        #expect(h.items.map(\.text) == ["a", "b"])
        #expect(h.items[0].id == first.id)
        #expect(h.items[0].date == Date(timeIntervalSince1970: 3))
        #expect(h.items[0].app == "Notes")
        #expect(dropped.map(\.id) == [again.id])
    }

    @Test func keepsAtMostTheLimit() {
        var h = ClipHistory(items: (0..<ClipHistory.maxItems).map { text("\($0)", at: TimeInterval(-$0)) })
        let dropped = h.add(text("new", at: 1))
        #expect(h.items.count == ClipHistory.maxItems)
        #expect(dropped.map(\.text) == ["\(ClipHistory.maxItems - 1)"])
    }

    @Test func touchMovesToTop() {
        var h = ClipHistory()
        let a = text("a", at: 1)
        h.add(a)
        h.add(text("b", at: 2))
        h.touch(a.id, at: Date(timeIntervalSince1970: 5))
        #expect(h.items.map(\.text) == ["a", "b"])
        #expect(h.items[0].date == Date(timeIntervalSince1970: 5))
    }

    @Test func pruneDropsOldItems() {
        var h = ClipHistory()
        h.add(text("old", at: 1))
        h.add(text("new", at: 100))
        let dropped = h.prune(before: Date(timeIntervalSince1970: 50))
        #expect(dropped.map(\.text) == ["old"])
        #expect(h.items.map(\.text) == ["new"])
    }

    @Test func searchMatchesEveryWordIgnoringCaseAndAccents() {
        var h = ClipHistory()
        h.add(text("Café au lait"))
        h.add(text("cafe noir"))
        h.add(text("tea"))
        #expect(h.search("CAFE").map(\.text) == ["cafe noir", "Café au lait"])
        #expect(h.search("cafe lait").map(\.text) == ["Café au lait"])
        #expect(h.search("  ").count == 3)
    }

    @Test func imagesMatchImageAndTheirApp() {
        var h = ClipHistory()
        h.add(ClipItem(kind: .image, text: "", imageFile: "x.png", width: 10, height: 20, digest: "i", date: .now, app: "Safari"))
        h.add(text("an imaginary thing"))
        #expect(h.search("image").count == 1)
        #expect(h.search("safari").count == 1)
        #expect(h.items.last?.title == "Image · 10 × 20")
    }

    @Test func titles() {
        #expect(text("\n\n  first line  \nsecond").title == "first line")
        #expect(text("   ").title == "Spaces")
        let files = ClipItem(kind: .files, text: "/a/one.txt\n/b/two.pdf", digest: "f", date: .now)
        #expect(files.paths == ["/a/one.txt", "/b/two.pdf"])
        #expect(files.title == "2 files: one.txt, two.pdf")
    }

    @Test func pinnedItemsComeFirstAndStay() {
        var h = ClipHistory()
        let old = text("old", at: 1)
        h.add(old)
        h.add(text("new", at: 100))
        h.setPinned(old.id, true)
        #expect(h.search("").map(\.text) == ["old", "new"])
        #expect(h.prune(before: Date(timeIntervalSince1970: 200)).map(\.text) == ["new"])
        h.add(text("newer", at: 300))
        #expect(h.removeAll().map(\.text) == ["newer"])
        #expect(h.items.map(\.text) == ["old"])
        #expect(h.pinnedCount == 1)
    }

    @Test func theLimitSparesPinnedItems() {
        var items = (0..<ClipHistory.maxItems).map { text("\($0)", at: TimeInterval(-$0)) }
        items[ClipHistory.maxItems - 1].pinned = true
        var h = ClipHistory(items: items)
        let dropped = h.add(text("new", at: 1))
        #expect(dropped.map(\.text) == ["\(ClipHistory.maxItems - 2)"])
        #expect(h.items.last?.pinned == true)
    }

    @Test func imagesMatchTheirText() {
        var h = ClipHistory()
        let image = ClipItem(kind: .image, text: "", imageFile: "x.png", digest: "i", date: .now)
        h.add(image)
        #expect(h.search("invoice").isEmpty)
        h.setImageText(image.id, "INVOICE 2026\nTotal")
        #expect(h.search("invoice total").count == 1)
    }

    @Test func colours() {
        #expect(text("#fff").color.map { [$0.red, $0.green, $0.blue, $0.alpha] } == [1, 1, 1, 1])
        #expect(text(" #FF000080 ").color.map { $0.red } == 1)
        #expect(text("#FF000080").color.map { ($0.alpha * 255).rounded() } == 128)
        #expect(text("#12345").color == nil)
        #expect(text("FF3366").color == nil)
        #expect(text("#GGGGGG").color == nil)
    }

    @Test func links() {
        #expect(text("https://example.com/a").link?.host() == "example.com")
        #expect(text("see https://example.com").link == nil)
        #expect(text("example.com").link == nil)
    }

    @Test func excerptStartsNearTheMatch() {
        let long = String(repeating: "word ", count: 40) + "needle here"
        #expect(ClipRow.excerpt(long, near: ["needle"]).hasPrefix("…"))
        #expect(ClipRow.excerpt(long, near: ["needle"]).contains("needle"))
        #expect(ClipRow.excerpt("needle first", near: ["needle"]) == "needle first")
    }

    @Test func agoIsShort() {
        let now = Date(timeIntervalSince1970: 1_000_000_000)
        #expect(ClipRow.ago(now.addingTimeInterval(-10), now: now) == "now")
        #expect(ClipRow.ago(now.addingTimeInterval(-300), now: now) == "5m")
        #expect(ClipRow.ago(now.addingTimeInterval(-3 * 3600), now: now) == "3h")
        #expect(ClipRow.ago(now.addingTimeInterval(-2 * 86_400), now: now) == "2d")
    }

    @Test func readsHistoriesSavedBeforePinning() throws {
        let json = #"{"items":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","kind":"text","text":"a","digest":"d","date":0}]}"#
        let h = try JSONDecoder().decode(ClipHistory.self, from: Data(json.utf8))
        #expect(h.items.first?.pinned == false)
        #expect(h.items.first?.imageText == nil)
    }

    @Test func roundTripsAsJSON() throws {
        var h = ClipHistory()
        h.add(text("a", at: 1))
        let data = try JSONEncoder().encode(h)
        #expect(try JSONDecoder().decode(ClipHistory.self, from: data) == h)
    }
}

@MainActor
@Suite struct ClipboardModelTests {
    func model(_ texts: [String]) -> ClipboardModel {
        var h = ClipHistory()
        for (i, t) in texts.enumerated() { h.add(text(t, at: TimeInterval(i))) }
        let m = ClipboardModel()
        m.setHistory(h)
        m.reset()
        return m
    }

    @Test func opensOnTheNewest() {
        let m = model(["a", "b", "c"])
        #expect(m.selected?.text == "c")
    }

    @Test func movesWithinTheList() {
        let m = model(["a", "b", "c"])
        m.move(by: 1)
        m.move(by: 1)
        m.move(by: 1)
        #expect(m.selected?.text == "a")
        m.move(by: -5)
        #expect(m.selected?.text == "c")
    }

    @Test func typingSearchesAndSelectsTheFirstMatch() {
        let m = model(["apple", "banana", "apricot"])
        m.type("ap")
        #expect(m.results.map(\.text) == ["apricot", "apple"])
        #expect(m.selected?.text == "apricot")
        m.deleteBackward()
        m.deleteBackward()
        #expect(m.results.count == 3)
    }

    @Test func deleteWordDropsTheLastWord() {
        let m = model(["apple pie", "banana"])
        m.type("apple pie  ")
        m.deleteWord()
        #expect(m.query == "apple ")
        m.deleteWord()
        #expect(m.query == "")
        m.deleteWord()
        #expect(m.query == "")
    }

    @Test func clickingOpensAnyItemAndMovingFollows() {
        var h = ClipHistory()
        let image = ClipItem(kind: .image, text: "", imageFile: "x.png", digest: "i", date: Date(timeIntervalSince1970: 1))
        let words = text("words", at: 2)
        h.add(image)
        h.add(words)
        let m = ClipboardModel()
        var changes = 0
        m.onPreviewChange = { changes += 1 }
        m.setHistory(h)
        m.reset()
        m.click(image.id)
        #expect(m.preview?.id == image.id)
        m.click(words.id)
        #expect(m.preview?.id == words.id)
        m.move(by: 1)
        #expect(m.preview?.id == image.id)
        #expect(changes == 3)
    }

    @Test func selectingKeepsThePaneShut() {
        let m = model(["a", "b"])
        let a = m.results[1]
        m.select(a.id)
        #expect(m.selected?.id == a.id)
        #expect(m.preview == nil)
    }

    @Test func spaceTogglesTheSelectedItem() {
        var h = ClipHistory()
        let image = ClipItem(kind: .image, text: "", imageFile: "x.png", digest: "i", date: .now)
        h.add(image)
        let m = ClipboardModel()
        m.setHistory(h)
        m.reset()
        m.togglePreview()
        #expect(m.preview?.id == image.id)
        m.togglePreview()
        #expect(m.preview == nil)
    }
}

@MainActor
@Suite struct ClipboardPanelKeyTests {
    @Test func keys() {
        #expect(ClipboardPanel.key(keyCode: 126, flags: [], characters: nil) == .up)
        #expect(ClipboardPanel.key(keyCode: 36, flags: [], characters: "\r") == .paste(alternate: false))
        #expect(ClipboardPanel.key(keyCode: 36, flags: .shift, characters: "\r") == .paste(alternate: true))
        #expect(ClipboardPanel.key(keyCode: 51, flags: .command, characters: nil) == .deleteHovered)
        #expect(ClipboardPanel.key(keyCode: 51, flags: .option, characters: nil) == .deleteWord)
        #expect(ClipboardPanel.key(keyCode: 51, flags: [], characters: nil) == .backspace)
        #expect(ClipboardPanel.key(keyCode: 49, flags: [], characters: " ") == .space)
        #expect(ClipboardPanel.key(keyCode: 18, flags: .command, characters: "1") == nil)
        #expect(ClipboardPanel.key(keyCode: 13, flags: .command, characters: "w") == .close)
        #expect(ClipboardPanel.key(keyCode: 0, flags: [], characters: "a") == .text("a"))
        #expect(ClipboardPanel.key(keyCode: 0, flags: .shift, characters: "A") == .text("A"))
        #expect(ClipboardPanel.key(keyCode: 49, flags: [], characters: " ") == .space)
        #expect(ClipboardPanel.key(keyCode: 8, flags: .command, characters: "c") == nil)
        #expect(ClipboardPanel.key(keyCode: 48, flags: [], characters: "\t") == nil)
    }
}

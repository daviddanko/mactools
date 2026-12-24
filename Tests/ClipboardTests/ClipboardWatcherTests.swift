import AppKit
import Testing
@testable import Clipboard

@MainActor
@Suite struct ClipboardWatcherTests {
    @Test func clearedOrBlankTextIsEmpty() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        #expect(ClipboardWatcher.isEmpty(pasteboard))
        pasteboard.setString("", forType: .string)
        #expect(ClipboardWatcher.isEmpty(pasteboard))
    }

    @Test func textAndUnknownTypesAreNotEmpty() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString(" ", forType: .string)
        #expect(!ClipboardWatcher.isEmpty(pasteboard))
        pasteboard.clearContents()
        pasteboard.setData(Data([1]), forType: .init("com.example.shape"))
        #expect(!ClipboardWatcher.isEmpty(pasteboard))
    }

    @Test func putsTextBackWithItsFormatting() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let html = Data("<b>a</b>".utf8)
        Paster.write(Copied(kind: .text, text: "a", html: html), to: pasteboard)
        #expect(pasteboard.string(forType: .string) == "a")
        #expect(pasteboard.data(forType: .html) == html)
    }
}

import ActionAPI
import AppKit
import Testing
@testable import Output

@Suite struct CopyActionTests {
    @Test @MainActor func copyWritesPNGAndCloses() async {
        let board = NSPasteboard(name: NSPasteboard.Name("mactools-test-\(UUID().uuidString)"))
        #expect(await CopyAction(pasteboard: board).perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil)) == .close)
        #expect(board.data(forType: .png)?.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
        board.releaseGlobally()
    }
}

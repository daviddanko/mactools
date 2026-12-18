import ActionAPI
import AppKit
import Imaging
import Testing
@testable import Output

@MainActor
final class FakeDestination: SaveDestination {
    let answer: (url: URL, format: ImageFormat)?
    private(set) var suggestedName: String?
    private(set) var suggestedFormat: ImageFormat?
    private(set) var cancels = 0

    init(_ answer: (url: URL, format: ImageFormat)?) {
        self.answer = answer
    }

    func choose(suggestedName: String, format: ImageFormat, window: NSWindow?) async -> (url: URL, format: ImageFormat)? {
        self.suggestedName = suggestedName
        suggestedFormat = format
        return answer
    }

    func cancel() {
        cancels += 1
    }
}

@MainActor
final class FailureCount {
    var value = 0
}

@Suite struct SaveActionTests {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mactools-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test @MainActor func savesPNGAndCloses() async throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("a.png")
        let destination = FakeDestination((file, .png))
        let failures = FailureCount()
        let result = await SaveAction(destination: destination, failed: { _ in failures.value += 1 }).perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        #expect(result == .close)
        #expect(failures.value == 0)
        #expect(try Data(contentsOf: file).prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
        let name = try #require(destination.suggestedName)
        #expect(name.hasPrefix("MacTools "))
        #expect(name.hasSuffix(".png"))
        #expect(destination.suggestedFormat == .png)
    }

    @Test @MainActor func savesJPEGWhenChosen() async throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("a.jpg")
        let result = await SaveAction(destination: FakeDestination((file, .jpeg)), failed: { _ in }).perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        #expect(result == .close)
        #expect(try Data(contentsOf: file).prefix(3) == Data([0xFF, 0xD8, 0xFF]))
    }

    @Test @MainActor func cancelStays() async {
        let failures = FailureCount()
        let result = await SaveAction(destination: FakeDestination(nil), failed: { _ in failures.value += 1 }).perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        #expect(result == .stay)
        #expect(failures.value == 0)
    }

    @Test @MainActor func failedWriteStays() async throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("missing-dir").appendingPathComponent("a.png")
        let failures = FailureCount()
        let result = await SaveAction(destination: FakeDestination((file, .png)), failed: { _ in failures.value += 1 }).perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        #expect(result == .stay)
        #expect(failures.value == 1)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test @MainActor func cancelForwardsToTheDestination() {
        let destination = FakeDestination(nil)
        SaveAction(destination: destination, failed: { _ in }).cancel()
        #expect(destination.cancels == 1)
    }
}

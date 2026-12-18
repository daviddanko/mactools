import ActionAPI
import AppKit
import Testing
@testable import Output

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

    @Test @MainActor func savesPNGIntoTheFolderAndCloses() async throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let failures = FailureCount()
        let result = await SaveAction(folder: { dir }, failed: { _ in failures.value += 1 }).perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        #expect(result == .close)
        #expect(failures.value == 0)
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        let file = try #require(files.first)
        #expect(files.count == 1)
        #expect(file.lastPathComponent.hasPrefix("MacTools "))
        #expect(file.pathExtension == "png")
        #expect(try Data(contentsOf: file).prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
    }

    @Test @MainActor func twoSavesInOneSecondKeepBoth() async throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let date = Date(timeIntervalSince1970: 1_797_494_701)
        let action = SaveAction(folder: { dir }, now: { date }, failed: { _ in })
        _ = await action.perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        _ = await action.perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).count == 2)
    }

    @Test @MainActor func missingFolderStays() async {
        let failures = FailureCount()
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("mactools-missing-\(UUID().uuidString)")
        let result = await SaveAction(folder: { missing }, failed: { _ in failures.value += 1 }).perform(image: TestImage.solid(width: 6, height: 3), context: ActionContext(window: nil))
        #expect(result == .stay)
        #expect(failures.value == 1)
    }
}

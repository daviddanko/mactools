import ActionAPI
import AppKit
import Testing
@testable import Editor

@MainActor
final class FakeAction: EditorAction {
    let id: String
    let title: String
    let symbol = "circle"
    private(set) var cancels = 0

    init(_ id: String) {
        self.id = id
        title = id
    }

    func perform(image: CGImage, context: ActionContext) async -> ActionResult {
        .close
    }

    func cancel() {
        cancels += 1
    }
}

@Suite struct EditorActionRunnerTests {
    @MainActor private func make() -> (EditorActionRunner, FakeAction, FakeAction) {
        let copy = FakeAction("copy")
        let save = FakeAction("save")
        return (EditorActionRunner(actions: EditorActions(copy: copy, save: save)), copy, save)
    }

    @Test @MainActor func mapsCommandsToActionsAndOutcomes() throws {
        let (runner, copy, save) = make()
        let saved = try #require(runner.action(for: .save))
        #expect(saved.0 === save)
        #expect(saved.1 == .saved)
        let copied = try #require(runner.action(for: .copy))
        #expect(copied.0 === copy)
        #expect(copied.1 == .copied)
        #expect(runner.action(for: .undo) == nil)
    }

    @Test @MainActor func beginRefusesARunningAction() {
        let (runner, _, _) = make()
        #expect(runner.begin("save"))
        #expect(!runner.begin("save"))
        runner.end("save")
        #expect(runner.begin("save"))
    }

    @Test @MainActor func closeCancelsPendingActions() {
        let (runner, copy, save) = make()
        runner.cancelAll()
        #expect(copy.cancels == 1)
        #expect(save.cancels == 1)
    }
}

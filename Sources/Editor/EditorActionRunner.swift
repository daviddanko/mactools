import ActionAPI

public struct EditorActions {
    public let copy: any EditorAction
    public let share: any EditorAction
    public let save: any EditorAction

    public init(copy: any EditorAction, share: any EditorAction, save: any EditorAction) {
        self.copy = copy
        self.share = share
        self.save = save
    }
}

@MainActor
final class EditorActionRunner {
    private let actions: EditorActions
    private var running: Set<String> = []

    init(actions: EditorActions) {
        self.actions = actions
    }

    func action(for command: EditorCommand) -> (any EditorAction, EditorOutcome)? {
        switch command {
        case .copy: (actions.copy, .copied)
        case .share: (actions.share, .shared)
        case .save: (actions.save, .saved)
        default: nil
        }
    }

    func begin(_ id: String) -> Bool {
        if id == actions.share.id {
            return true
        }
        return running.insert(id).inserted
    }

    func end(_ id: String) {
        running.remove(id)
    }

    func cancelAll() {
        actions.copy.cancel()
        actions.share.cancel()
        actions.save.cancel()
    }
}

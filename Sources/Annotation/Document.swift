public struct Document: Sendable {
    public private(set) var items: [any Annotation] = []
    private var redoStack: [any Annotation] = []
    public private(set) var revision = 0

    public init() {}

    public var canUndo: Bool { !items.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    public mutating func add(_ annotation: any Annotation) {
        items.append(annotation)
        redoStack.removeAll()
        revision += 1
    }

    public mutating func undo() {
        guard let last = items.popLast() else { return }
        redoStack.append(last)
        revision += 1
    }

    public mutating func redo() {
        guard let last = redoStack.popLast() else { return }
        items.append(last)
        revision += 1
    }
}

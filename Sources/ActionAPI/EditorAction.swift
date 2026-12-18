import AppKit

public enum ActionResult: Sendable, Equatable {
    case close
    case stay
}

@MainActor
public protocol EditorAction: AnyObject {
    var id: String { get }
    var title: String { get }
    var symbol: String { get }
    func perform(image: CGImage, context: ActionContext) async -> ActionResult
    func cancel()
}

extension EditorAction {
    public func cancel() {}
}

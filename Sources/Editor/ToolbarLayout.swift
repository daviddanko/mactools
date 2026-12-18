import CoreGraphics
import ToolAPI

enum ToolbarControl: String, CaseIterable, Sendable {
    case selectText
}

enum ToolbarItem: Hashable, Sendable {
    case tool(ToolID)
    case control(ToolbarControl)
}

/// The toolbar is fixed: the drawing tools in the registry's order, then
/// Select Text. Copy, save and undo are keys only (⌘C, ⌘S, ⌘Z).
enum ToolbarLayout {
    static func items(_ tools: ToolRegistry) -> [ToolbarItem] {
        tools.descriptors.map { .tool($0.id) } + [.control(.selectText)]
    }
}

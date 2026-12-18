import CoreGraphics
import ToolAPI

enum ToolbarControl: String, CaseIterable, Sendable {
    case selectText, undo, redo, share, save, copy
}

enum ToolbarItem: Hashable, Sendable {
    case tool(ToolID)
    case control(ToolbarControl)
    case divider(Int)
    case space
}

/// The toolbar is fixed: the drawing tools in the registry's order, Select
/// Text, then undo and redo, and the output buttons on the right.
enum ToolbarLayout {
    static func items(_ tools: ToolRegistry) -> [ToolbarItem] {
        tools.descriptors.map { .tool($0.id) } + [
            .control(.selectText), .divider(1),
            .control(.undo), .control(.redo), .space,
            .control(.share), .control(.save), .control(.copy),
        ]
    }
}

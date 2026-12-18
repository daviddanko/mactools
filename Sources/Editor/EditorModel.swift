import AppKit
import Annotation
import MacToolsCore
import CoreGraphics
import Foundation
import Observation
import ToolAPI

@MainActor
@Observable
final class EditorModel {
    let tools: ToolRegistry
    var document = Document()
    var currentTool: ToolID
    let style: Style
    var draft: (any Annotation)?
    var hovered: String?
    var selectTextToggle = false
    var optionHeld = false
    var liveTextPhase: LiveTextPhase = .idle
    var analysedRevision: Int?
    @ObservationIgnored var wasSelectingText = false
    @ObservationIgnored var onSelectTextChanged: (@MainActor () -> Void)?
    @ObservationIgnored var onDocumentChanged: (@MainActor () -> Void)?
    var tip: ToolbarTip?
    @ObservationIgnored var pendingTip: ToolbarTip?
    @ObservationIgnored var tipHiddenAt: Date?
    @ObservationIgnored var scheduleTip: (@MainActor (String) -> Void)?
    @ObservationIgnored var onTipChanged: (@MainActor (ToolbarTip?) -> Void)?
    @ObservationIgnored private var draftTool: (any Tool)?
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored var onCommand: (@MainActor (EditorCommand) -> Void)?
    @ObservationIgnored var onToolbarInteraction: (@MainActor () -> Void)?
    @ObservationIgnored weak var shareAnchor: NSView?

    init(tools: ToolRegistry, pixelsPerPoint: CGFloat, preferences: EditorPreferences = .defaults, now: @escaping () -> Date = Date.init) {
        self.tools = tools
        self.now = now
        currentTool = tools.tool(for: ToolID(rawValue: preferences.toolID))?.descriptor.id ?? tools.first.descriptor.id
        style = Style(pixelsPerPoint: pixelsPerPoint)
    }

    var canUndo: Bool { document.canUndo }
    var canRedo: Bool { document.canRedo }

    var activeTool: any Tool {
        tools.tool(for: currentTool) ?? tools.first
    }

    func descriptor(_ id: ToolID) -> ToolDescriptor? {
        tools.tool(for: id)?.descriptor
    }

    var annotationsToDraw: [any Annotation] {
        draft.map { document.items + [$0] } ?? document.items
    }

    var preferences: EditorPreferences {
        EditorPreferences(toolID: currentTool.rawValue)
    }

    func selectTool(_ id: ToolID) {
        guard tools.tool(for: id) != nil else { return }
        currentTool = id
        leaveSelectText()
    }

    func fromToolbar(_ action: () -> Void) {
        hideTip()
        action()
        onToolbarInteraction?()
    }

    func beginDraft(at point: CGPoint, modifiers: ToolModifiers) {
        guard !isSelectingText else { return }
        let tool = activeTool
        draftTool = tool
        draft = tool.begin(at: point, style: style, modifiers: modifiers)
    }

    func moveDraft(to point: CGPoint, modifiers: ToolModifiers) {
        guard let tool = draftTool, let current = draft else { return }
        draft = tool.update(current, to: point, modifiers: modifiers)
    }

    func endDraft(at point: CGPoint, modifiers: ToolModifiers) {
        guard let tool = draftTool, let current = draft else { return }
        let updated = tool.update(current, to: point, modifiers: modifiers)
        draft = nil
        draftTool = nil
        if let finished = tool.finish(updated) {
            document.add(finished)
            onDocumentChanged?()
        }
        selectTextMayHaveChanged()
    }
}

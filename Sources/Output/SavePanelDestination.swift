import AppKit
import Imaging

@MainActor
public final class SavePanelDestination: SaveDestination {
    private var picker: FormatPicker?
    private var panel: NSSavePanel?
    private weak var parent: NSWindow?

    public init() {}

    public func choose(suggestedName: String, format: ImageFormat, window: NSWindow?) async -> (url: URL, format: ImageFormat)? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = suggestedName
        panel.allowedContentTypes = [format.contentType]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        let picker = FormatPicker(panel: panel, selected: format)
        self.picker = picker
        panel.accessoryView = picker.view
        self.panel = panel
        parent = window
        defer {
            self.picker = nil
            self.panel = nil
            parent = nil
        }
        let response: NSApplication.ModalResponse = await withCheckedContinuation { continuation in
            if let window {
                panel.beginSheetModal(for: window) { continuation.resume(returning: $0) }
            } else {
                panel.begin { continuation.resume(returning: $0) }
            }
        }
        guard response == .OK, let url = panel.url else { return nil }
        return (url, picker.selected)
    }

    public func cancel() {
        guard let panel else { return }
        if let parent, parent.attachedSheet === panel {
            parent.endSheet(panel, returnCode: .cancel)
        } else {
            panel.cancel(nil)
        }
    }
}

@MainActor
final class FormatPicker: NSObject {
    let view: NSView
    private(set) var selected: ImageFormat
    private weak var panel: NSSavePanel?
    private let popup: NSPopUpButton

    init(panel: NSSavePanel, selected: ImageFormat) {
        self.panel = panel
        self.selected = selected
        let label = NSTextField(labelWithString: "Format:")
        let popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.addItems(withTitles: ImageFormat.allCases.map(\.title))
        popup.selectItem(at: ImageFormat.allCases.firstIndex(of: selected) ?? 0)
        let stack = NSStackView(views: [label, popup])
        stack.orientation = .horizontal
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 10, left: 20, bottom: 10, right: 20)
        stack.frame = CGRect(origin: .zero, size: stack.fittingSize)
        self.popup = popup
        self.view = stack
        super.init()
        popup.target = self
        popup.action = #selector(changed(_:))
    }

    @objc private func changed(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard ImageFormat.allCases.indices.contains(index), let panel else { return }
        let format = ImageFormat.allCases[index]
        selected = format
        panel.allowedContentTypes = [format.contentType]
        panel.nameFieldStringValue = SaveName.renamed(panel.nameFieldStringValue, to: format)
    }
}

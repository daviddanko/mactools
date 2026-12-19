import Foundation
import Observation

/// What the history panel shows: the search, the items matching it, the
/// selected one, the one under the mouse, and the item opened beside the list.
@MainActor
@Observable
final class ClipboardModel {
    private(set) var history = ClipHistory()
    private(set) var query = ""
    private(set) var results: [ClipItem] = []
    private(set) var selectedID: UUID?
    /// The item shown whole in the pane beside the list, opened by clicking it.
    private(set) var previewID: UUID?
    /// The row under the mouse, lit faintly.
    private(set) var hoveredID: UUID?
    /// Tapping Option: the panel goes solid and the pointer an I-beam, for
    /// selecting text in the opened item and copying it with ⌘C.
    private(set) var textMode = false
    /// Option is held: the panel goes solid while it is, to read the text.
    var optionHeld = false
    /// Briefly true after text mode copied a selection.
    private(set) var copied = false
    @ObservationIgnored private var copiedTask: Task<Void, Never>?
    var preferPlainText = false
    var pasteAllowed = true

    /// The panel widens or narrows when the image pane opens or closes.
    @ObservationIgnored var onPreviewChange: (@MainActor () -> Void)?

    /// The search's words, to light up in the rows and the pane.
    var words: [String] { ClipHistory.words(query) }

    var selected: ClipItem? {
        results.first { $0.id == selectedID }
    }

    var preview: ClipItem? {
        guard let previewID else { return nil }
        return history.items.first { $0.id == previewID }
    }

    /// The history changed (a copy, a paste, pruning): keep the search and,
    /// if it's still there, the selection.
    func setHistory(_ history: ClipHistory) {
        self.history = history
        refilter(keepSelection: true)
    }

    /// The panel opens: a new search, the newest item selected.
    func reset() {
        query = ""
        textMode = false
        optionHeld = false
        refilter(keepSelection: false)
        setPreview(nil)
    }

    func type(_ text: String) {
        query += text
        refilter(keepSelection: false)
    }

    func deleteBackward() {
        guard !query.isEmpty else { return }
        query.removeLast()
        refilter(keepSelection: false)
    }

    /// ⌘⌫ or ⌥⌫: the last word of the search, and the spaces after it.
    func deleteWord() {
        guard !query.isEmpty else { return }
        while query.last?.isWhitespace == true { query.removeLast() }
        while let last = query.last, !last.isWhitespace { query.removeLast() }
        refilter(keepSelection: false)
    }

    func clearQuery() {
        query = ""
        refilter(keepSelection: false)
    }

    /// Up (-1) or down (+1) the list; an open pane follows the selection.
    func move(by step: Int) {
        guard !results.isEmpty else { return }
        let index = results.firstIndex { $0.id == selectedID } ?? -1
        let next = min(max(index + step, 0), results.count - 1)
        selectedID = results[next].id
        if previewID != nil { setPreview(results[next].id) }
    }

    /// A click: selects the item and opens it beside the list.
    func click(_ id: UUID) {
        selectedID = id
        setPreview(results.contains { $0.id == id } ? id : nil)
    }

    /// Selects without opening, as a right-click does.
    func select(_ id: UUID) {
        guard results.contains(where: { $0.id == id }) else { return }
        selectedID = id
        if previewID != nil { setPreview(id) }
    }

    func hover(_ id: UUID?) {
        hoveredID = id
    }

    /// Space: opens or closes the selected item.
    func togglePreview() {
        guard let selected else { return }
        setPreview(previewID == nil ? selected.id : nil)
    }

    /// Opens the selected item too, as that's where the text is.
    func toggleTextMode() {
        textMode.toggle()
        if textMode, previewID == nil, let selected { setPreview(selected.id) }
    }

    func showCopied() {
        copied = true
        copiedTask?.cancel()
        copiedTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            self?.copied = false
        }
    }

    func closePreview() {
        setPreview(nil)
    }

    private func setPreview(_ id: UUID?) {
        guard id != previewID else { return }
        previewID = id
        onPreviewChange?()
    }

    private func refilter(keepSelection: Bool) {
        results = history.search(query)
        if keepSelection, let selectedID, results.contains(where: { $0.id == selectedID }) {
            // Keep it.
        } else {
            selectedID = results.first?.id
        }
        if let previewID, !history.items.contains(where: { $0.id == previewID }) {
            setPreview(nil)
        }
    }
}

import Foundation
import Observation

/// What the history panel shows: the search, the items matching it, the
/// selected one, and the image opened beside the list.
@MainActor
@Observable
final class ClipboardModel {
    private(set) var history = ClipHistory()
    private(set) var query = ""
    private(set) var results: [ClipItem] = []
    private(set) var selectedID: UUID?
    /// The image shown in the pane beside the list, opened by clicking it.
    private(set) var previewID: UUID?
    var preferPlainText = false
    var pasteAllowed = true

    /// The panel widens or narrows when the image pane opens or closes.
    @ObservationIgnored var onPreviewChange: (@MainActor () -> Void)?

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

    func clearQuery() {
        query = ""
        refilter(keepSelection: false)
    }

    /// Up (-1) or down (+1) the list; the image pane follows to another image
    /// and closes on text.
    func move(by step: Int) {
        guard !results.isEmpty else { return }
        let index = results.firstIndex { $0.id == selectedID } ?? -1
        let next = min(max(index + step, 0), results.count - 1)
        selectedID = results[next].id
        if previewID != nil { setPreview(results[next].kind == .image ? results[next].id : nil) }
    }

    /// A click: selects the item; an image opens beside the list, text closes it.
    func click(_ id: UUID) {
        selectedID = id
        let item = results.first { $0.id == id }
        setPreview(item?.kind == .image ? id : nil)
    }

    /// Space: opens or closes the selected image.
    func togglePreview() {
        guard let selected, selected.kind == .image else { return }
        setPreview(previewID == nil ? selected.id : nil)
    }

    func closePreview() {
        setPreview(nil)
    }

    /// The nth result (from 0), for ⌘1–⌘9.
    func result(at index: Int) -> ClipItem? {
        results.indices.contains(index) ? results[index] : nil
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

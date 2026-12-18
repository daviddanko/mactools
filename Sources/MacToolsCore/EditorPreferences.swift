import Foundation

/// What the editor remembers between captures: only the tool last used. Colour
/// and width are fixed, and so is the toolbar.
public struct EditorPreferences: VersionedSettings {
    public static let schemaVersion = 4
    public static let defaults = EditorPreferences(toolID: "brush")

    public var toolID: String

    public init(toolID: String) {
        self.toolID = toolID
    }

    /// Every older schema stored the tool under the same key; the rest is dropped.
    public static func migrate(fromVersion: Int, data: Data) -> EditorPreferences? {
        guard fromVersion < schemaVersion, let old = try? JSONDecoder().decode(StoredTool.self, from: data) else { return nil }
        return EditorPreferences(toolID: old.toolID)
    }
}

private struct StoredTool: Decodable {
    var toolID: String
}

extension SettingsSlot {
    public static func editor(store: any SettingsStore) -> SettingsSlot {
        SettingsSlot(store: store, key: "editor.preferences")
    }
}

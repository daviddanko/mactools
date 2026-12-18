import Foundation
import Testing
@testable import MacToolsCore

@MainActor
@Suite struct EditorPreferencesTests {
    @Test func defaultsToThePen() {
        #expect(EditorPreferences.defaults.toolID == "brush")
    }

    @Test func editorSlotUsesItsKey() {
        let store = InMemorySettingsStore()
        let slot = SettingsSlot.editor(store: store)
        let value = EditorPreferences(toolID: "arrow")
        slot.save(value)
        #expect(store.keys == ["editor.preferences"])
        #expect(slot.load(EditorPreferences.self) == value)
    }
}

@MainActor
@Suite struct EditorPreferencesMigrationTests {
    @Test func everyOlderSchemaKeepsOnlyTheTool() throws {
        let payloads = [
            (1, ##"{"toolID":"arrow","shapeToolID":"circle","colorHex":"#112233","customColorHex":"#112233","widthIndex":4}"##),
            (2, ##"{"toolID":"arrow","shapeToolID":"circle","colorHex":"#112233","customColorHex":null,"widthIndex":4,"hideToolID":"pixelate"}"##),
            (3, ##"{"toolID":"arrow","shapeToolID":"rectangle","colorHex":"#E5534B","widthIndex":2,"hideToolID":"redact","toolbarOrder":[],"toolbarHidden":[]}"##),
        ]
        for (version, payload) in payloads {
            let store = InMemorySettingsStore()
            store.set(try envelope(version: version, payload: payload), forKey: "editor.preferences")
            #expect(SettingsSlot.editor(store: store).load(EditorPreferences.self) == EditorPreferences(toolID: "arrow"))
        }
    }
}

import Foundation
import Testing
@testable import MacToolsCore

struct Sample: VersionedSettings {
    static let schemaVersion = 2
    static let defaults = Sample(name: "default", count: 0)
    var name: String
    var count: Int

    static func migrate(fromVersion: Int, data: Data) -> Sample? {
        guard fromVersion == 1, let old = try? JSONDecoder().decode([String: String].self, from: data) else { return nil }
        return Sample(name: old["name"] ?? "default", count: 0)
    }
}

func envelope(version: Int, payload: String) throws -> Data {
    try JSONSerialization.data(withJSONObject: ["version": version, "payload": Data(payload.utf8).base64EncodedString()])
}

@MainActor
@Suite struct SettingsSlotTests {
    let store = InMemorySettingsStore()

    @Test func roundTrips() {
        let slot = SettingsSlot(store: store, key: "sample")
        slot.save(Sample(name: "x", count: 3))
        #expect(slot.load(Sample.self) == Sample(name: "x", count: 3))
    }

    @Test func missingReturnsDefaults() {
        #expect(SettingsSlot(store: store, key: "sample").load(Sample.self) == .defaults)
    }

    @Test func corruptDataFallsBack() {
        store.set(Data("not json".utf8), forKey: "sample")
        #expect(SettingsSlot(store: store, key: "sample").load(Sample.self) == .defaults)
    }

    @Test func olderVersionMigrates() throws {
        store.set(try envelope(version: 1, payload: #"{"name":"old"}"#), forKey: "sample")
        #expect(SettingsSlot(store: store, key: "sample").load(Sample.self) == Sample(name: "old", count: 0))
    }

    @Test func newerVersionUsesDefaults() throws {
        let stored = try envelope(version: 3, payload: #"{"name":"future","count":9,"extra":true}"#)
        store.set(stored, forKey: "sample")
        #expect(SettingsSlot(store: store, key: "sample").load(Sample.self) == .defaults)
        #expect(store.data(forKey: "sample") == stored)
    }
}

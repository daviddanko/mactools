import Foundation
import os

@MainActor
public struct SettingsSlot {
    private let store: any SettingsStore
    private let key: String
    private let log = Log.logger("settings")

    public init(store: any SettingsStore, key: String) {
        self.store = store
        self.key = key
    }

    public static func app(store: any SettingsStore) -> SettingsSlot {
        SettingsSlot(store: store, key: "app.settings")
    }

    public func load<T: VersionedSettings>(_ type: T.Type) -> T {
        guard let data = store.data(forKey: key) else { return T.defaults }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else {
            log.error("Unreadable settings at \(key, privacy: .public), using defaults")
            return T.defaults
        }
        if envelope.version == T.schemaVersion {
            guard let value = try? JSONDecoder().decode(T.self, from: envelope.payload) else {
                log.error("Undecodable settings at \(key, privacy: .public), using defaults")
                return T.defaults
            }
            return value
        }
        if envelope.version < T.schemaVersion {
            return T.migrate(fromVersion: envelope.version, data: envelope.payload) ?? T.defaults
        }
        log.notice("Settings at \(key, privacy: .public) are from a newer version, using defaults")
        return T.defaults
    }

    public func save<T: VersionedSettings>(_ value: T) {
        do {
            let payload = try JSONEncoder().encode(value)
            let data = try JSONEncoder().encode(Envelope(version: T.schemaVersion, payload: payload))
            store.set(data, forKey: key)
        } catch {
            log.error("Could not save settings at \(key, privacy: .public)")
        }
    }
}

private struct Envelope: Codable {
    let version: Int
    let payload: Data
}

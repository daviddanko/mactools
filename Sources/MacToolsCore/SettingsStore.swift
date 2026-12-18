import Foundation

@MainActor
public protocol SettingsStore: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ data: Data?, forKey key: String)
}

@MainActor
public final class UserDefaultsSettingsStore: SettingsStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func data(forKey key: String) -> Data? {
        defaults.data(forKey: key)
    }

    public func set(_ data: Data?, forKey key: String) {
        if let data {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}

@MainActor
public final class InMemorySettingsStore: SettingsStore {
    private var storage: [String: Data] = [:]

    public init() {}

    public var keys: [String] { storage.keys.sorted() }

    public func data(forKey key: String) -> Data? {
        storage[key]
    }

    public func set(_ data: Data?, forKey key: String) {
        storage[key] = data
    }
}

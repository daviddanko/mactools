import Foundation

public protocol VersionedSettings: Codable, Sendable, Equatable {
    static var schemaVersion: Int { get }
    static var defaults: Self { get }
    static func migrate(fromVersion: Int, data: Data) -> Self?
}

extension VersionedSettings {
    public static func migrate(fromVersion: Int, data: Data) -> Self? {
        nil
    }
}

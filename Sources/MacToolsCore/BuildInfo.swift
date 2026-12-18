import Foundation

public struct BuildInfo: Equatable, Sendable {
    public static let versionKey = "CFBundleShortVersionString"
    public static let commitKey = "MacToolsCommit"

    public let version: String
    public let commit: String

    public init(version: String, commit: String) {
        self.version = version
        self.commit = commit
    }

    public init(infoDictionary: [String: Any]?) {
        self.init(
            version: Self.nonEmptyString(infoDictionary?[Self.versionKey]) ?? "dev",
            commit: Self.nonEmptyString(infoDictionary?[Self.commitKey]) ?? "unknown"
        )
    }

    public var displayString: String {
        "\(version) (\(commit))"
    }

    public static var current: BuildInfo {
        BuildInfo(infoDictionary: Bundle.main.infoDictionary)
    }

    private static func nonEmptyString(_ value: Any?) -> String? {
        guard let string = value as? String, !string.isEmpty else { return nil }
        return string
    }
}

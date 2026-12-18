import Foundation

public struct MountedVolume: Equatable, Sendable {
    public let url: URL
    public let name: String
    public let imageURL: URL?

    public init(url: URL, name: String, imageURL: URL?) {
        self.url = url
        self.name = name
        self.imageURL = imageURL
    }
}

public enum InstallAction: Equatable, Sendable {
    case none
    case moveToApplications
    case cleanUp([MountedVolume])
}

public enum InstallCheck {
    public static let volumeName = "MacTools"

    public static func isRunningFromImage(bundlePath: String) -> Bool {
        bundlePath.contains("/AppTranslocation/") || bundlePath.hasPrefix("/Volumes/\(volumeName)/") || bundlePath.hasPrefix("/Volumes/\(volumeName) ")
    }

    public static func isInstalled(bundlePath: String, home: String) -> Bool {
        bundlePath.hasPrefix("/Applications/") || bundlePath.hasPrefix(home + "/Applications/")
    }

    public static func action(bundlePath: String, home: String, volumes: [MountedVolume]) -> InstallAction {
        if isRunningFromImage(bundlePath: bundlePath) {
            return .moveToApplications
        }
        guard isInstalled(bundlePath: bundlePath, home: home) else { return .none }
        let matching = volumes.filter { $0.name == volumeName && $0.imageURL != nil }
        return matching.isEmpty ? .none : .cleanUp(matching)
    }

    public static func imagePaths(hdiutilInfo data: Data) -> [String: URL] {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let images = plist["images"] as? [[String: Any]] else { return [:] }
        var result: [String: URL] = [:]
        for image in images {
            guard let path = image["image-path"] as? String else { continue }
            for entity in image["system-entities"] as? [[String: Any]] ?? [] {
                if let mount = entity["mount-point"] as? String {
                    result[mount] = URL(fileURLWithPath: path)
                }
            }
        }
        return result
    }
}

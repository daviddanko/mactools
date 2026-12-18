import UniformTypeIdentifiers

public enum ImageFormat: String, Sendable, CaseIterable {
    case png
    case jpeg

    public var title: String {
        switch self {
        case .png: "PNG"
        case .jpeg: "JPEG"
        }
    }

    public var fileExtension: String {
        switch self {
        case .png: "png"
        case .jpeg: "jpg"
        }
    }

    public var contentType: UTType {
        switch self {
        case .png: .png
        case .jpeg: .jpeg
        }
    }
}

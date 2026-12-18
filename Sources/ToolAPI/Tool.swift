import Annotation
import CoreGraphics

public struct ToolID: RawRepresentable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

public struct ToolModifiers: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let shift = ToolModifiers(rawValue: 1 << 0)
}

public struct ToolDescriptor: Sendable {
    public let id: ToolID
    public let name: String
    public let symbol: String
    public let key: Character
    public let summary: String?

    public init(id: ToolID, name: String, symbol: String, key: Character, summary: String? = nil) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.key = key
        self.summary = summary
    }
}

/// A drawing tool: a drag on the image makes one mark.
public protocol Tool: Sendable {
    static var descriptor: ToolDescriptor { get }
    func begin(at point: CGPoint, style: Style, modifiers: ToolModifiers) -> any Annotation
    func update(_ annotation: any Annotation, to point: CGPoint, modifiers: ToolModifiers) -> any Annotation
    func finish(_ annotation: any Annotation) -> (any Annotation)?
}

extension Tool {
    public var descriptor: ToolDescriptor {
        Self.descriptor
    }
}

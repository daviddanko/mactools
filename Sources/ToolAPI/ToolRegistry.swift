public enum ToolRegistryError: Error, Equatable {
    case empty
    case duplicateID(ToolID)
}

public struct ToolRegistry: Sendable {
    public let tools: [any Tool]

    public init(_ tools: [any Tool]) throws {
        guard !tools.isEmpty else { throw ToolRegistryError.empty }
        var ids = Set<ToolID>()
        for tool in tools {
            let descriptor = tool.descriptor
            guard ids.insert(descriptor.id).inserted else { throw ToolRegistryError.duplicateID(descriptor.id) }
        }
        self.tools = tools
    }

    public var descriptors: [ToolDescriptor] {
        tools.map(\.descriptor)
    }

    public var first: any Tool {
        tools[0]
    }

    public func tool(for id: ToolID) -> (any Tool)? {
        tools.first { $0.descriptor.id == id }
    }
}

public enum ToolRegistryError: Error, Equatable {
    case empty
    case duplicateID(ToolID)
    case duplicateKey(Character)
}

public struct ToolRegistry: Sendable {
    public let tools: [any Tool]

    public init(_ tools: [any Tool]) throws {
        guard !tools.isEmpty else { throw ToolRegistryError.empty }
        var ids = Set<ToolID>()
        var keys = Set<Character>()
        for tool in tools {
            let descriptor = tool.descriptor
            guard ids.insert(descriptor.id).inserted else { throw ToolRegistryError.duplicateID(descriptor.id) }
            let key = Character(descriptor.key.lowercased())
            guard keys.insert(key).inserted else { throw ToolRegistryError.duplicateKey(key) }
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

    public func tool(forKey key: Character) -> (any Tool)? {
        let wanted = key.lowercased()
        return tools.first { $0.descriptor.key.lowercased() == wanted }
    }
}

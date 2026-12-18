import Testing
import ToolAPI
@testable import StandardTools

@Suite struct ToolRegistryTests {
    @Test func registryLooksUpByID() throws {
        let registry = try ToolRegistry([BrushTool()])
        #expect(registry.tool(for: ToolID(rawValue: "brush")) != nil)
        #expect(registry.first.descriptor.id == ToolID(rawValue: "brush"))
    }

    @Test func registryRejectsDuplicates() {
        #expect(throws: ToolRegistryError.duplicateID(ToolID(rawValue: "brush"))) { try ToolRegistry([BrushTool(), BrushTool()]) }
        #expect(throws: ToolRegistryError.empty) { try ToolRegistry([]) }
    }
}

import Testing
import ToolAPI
@testable import StandardTools

@Suite struct ToolSummaryTests {
    @Test func everyStandardToolExplainsItself() {
        let descriptors = [BrushTool.descriptor, ArrowTool.descriptor, RectangleTool.descriptor, RedactTool.descriptor]
        for descriptor in descriptors {
            #expect(!(descriptor.summary ?? "").isEmpty, "\(descriptor.name) has no summary")
        }
        #expect(BrushTool.descriptor.summary == "Draw freehand. A click leaves a dot.")
    }
}
